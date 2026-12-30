// Decodes a video file with FFmpeg for the app to show and play itself: RGBA
// pictures scaled to fit a given box, and 48 kHz stereo 16-bit sound.
//
// One thread reads packets, one decodes pictures and one decodes sound. The
// app takes what is ready without blocking, and says where its clock is, so
// that pictures that are already late are dropped instead of converted.
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/imgutils.h>
#include <libswresample/swresample.h>
#include <libswscale/swscale.h>

#define EXPORT __attribute__((visibility("default")))
#define RATE 48000
#define FRAMES 3                     // Pictures decoded ahead.
#define SOUND (RATE)                 // Sample frames decoded ahead: a second.
#define QUEUE_BYTES (8 * 1024 * 1024)
#define QUEUE_LIMIT (32 * 1024 * 1024)
#define LATE_MS 100

typedef struct node {
  AVPacket *packet;
  struct node *next;
} node;

typedef struct {
  node *first, *last;
  size_t bytes;
} queue;

typedef struct wv {
  AVFormatContext *format;
  AVCodecContext *video, *audio;
  int video_stream, audio_stream;
  struct SwsContext *scale;
  struct SwrContext *resample;
  int width, height;  // Of the pictures handed out.

  pthread_mutex_t lock;
  pthread_cond_t changed;
  pthread_t reader, video_thread, audio_thread;
  int running, quit, ended;
  int video_done, audio_done;
  int64_t from_ms;   // Where playing last started from.
  int64_t clock_ms;  // Where the app's clock is.

  queue pictures, sounds;  // Packets waiting to be decoded.

  uint8_t *frames[FRAMES];
  int64_t times[FRAMES];
  int head, count;

  int16_t *sound;  // A ring of stereo sample frames.
  size_t sound_head, sound_count;
} wv;

static int quitting(wv *v) {
  pthread_mutex_lock(&v->lock);
  int quit = v->quit;
  pthread_mutex_unlock(&v->lock);
  return quit;
}

// Gives up on a read that would hold up a stop.
static int interrupted(void *opaque) { return quitting(opaque); }

static void queue_clear(queue *q) {
  while (q->first) {
    node *n = q->first;
    q->first = n->next;
    av_packet_free(&n->packet);
    free(n);
  }
  q->last = NULL;
  q->bytes = 0;
}

// Takes the packet over. Called with the lock held.
static void queue_put(queue *q, AVPacket *packet) {
  node *n = malloc(sizeof *n);
  if (!n) {
    av_packet_free(&packet);
    return;
  }
  n->packet = packet;
  n->next = NULL;
  if (q->last) q->last->next = n;
  else q->first = n;
  q->last = n;
  q->bytes += packet->size;
}

// The next packet, or NULL at the end of the file or when stopping.
static AVPacket *queue_take(wv *v, queue *q) {
  AVPacket *packet = NULL;
  pthread_mutex_lock(&v->lock);
  while (!q->first && !v->ended && !v->quit) pthread_cond_wait(&v->changed, &v->lock);
  if (q->first && !v->quit) {
    node *n = q->first;
    q->first = n->next;
    if (!q->first) q->last = NULL;
    packet = n->packet;
    q->bytes -= packet->size;
    free(n);
    pthread_cond_broadcast(&v->changed);
  }
  pthread_mutex_unlock(&v->lock);
  return packet;
}

// Whether the reader should wait: enough is queued, and no decoder is starved.
static int full(wv *v) {
  size_t bytes = v->pictures.bytes + v->sounds.bytes;
  int starved = (v->video && !v->pictures.first) || (v->audio && !v->sounds.first);
  return bytes > QUEUE_LIMIT || (bytes > QUEUE_BYTES && !starved);
}

static void *read_packets(void *opaque) {
  wv *v = opaque;
  for (;;) {
    pthread_mutex_lock(&v->lock);
    while (full(v) && !v->quit) pthread_cond_wait(&v->changed, &v->lock);
    int quit = v->quit;
    pthread_mutex_unlock(&v->lock);
    if (quit) return NULL;
    AVPacket *packet = av_packet_alloc();
    if (!packet || av_read_frame(v->format, packet) < 0) {
      av_packet_free(&packet);
      break;
    }
    pthread_mutex_lock(&v->lock);
    if (v->video && packet->stream_index == v->video_stream) queue_put(&v->pictures, packet);
    else if (v->audio && packet->stream_index == v->audio_stream) queue_put(&v->sounds, packet);
    else av_packet_free(&packet);
    pthread_cond_broadcast(&v->changed);
    pthread_mutex_unlock(&v->lock);
  }
  pthread_mutex_lock(&v->lock);
  v->ended = 1;
  pthread_cond_broadcast(&v->changed);
  pthread_mutex_unlock(&v->lock);
  return NULL;
}

// When a frame is shown or heard, from the start of the file.
static int64_t time_of(wv *v, int stream, const AVFrame *frame) {
  int64_t at = frame->best_effort_timestamp;
  if (at == AV_NOPTS_VALUE) return 0;
  int64_t ms = av_rescale_q(at, v->format->streams[stream]->time_base, (AVRational){1, 1000});
  if (v->format->start_time != AV_NOPTS_VALUE) ms -= v->format->start_time / (AV_TIME_BASE / 1000);
  return ms;
}

static void show(wv *v, const AVFrame *frame) {
  int64_t at = time_of(v, v->video_stream, frame);
  pthread_mutex_lock(&v->lock);
  int64_t clock = v->clock_ms;
  int skip = at < v->from_ms - 20;
  int late = !skip && at < clock - LATE_MS;
  pthread_mutex_unlock(&v->lock);
  // A decoder that is behind also leaves out the pictures nothing builds on.
  v->video->skip_frame = late ? AVDISCARD_NONREF : AVDISCARD_DEFAULT;
  if (skip) return;
  // A late picture is still shown now and then, so it never freezes.
  if (late && at % 500 > 40) return;

  pthread_mutex_lock(&v->lock);
  while (v->count == FRAMES && !v->quit) pthread_cond_wait(&v->changed, &v->lock);
  int quit = v->quit;
  int slot = (v->head + v->count) % FRAMES;
  pthread_mutex_unlock(&v->lock);
  if (quit) return;

  // The slot is this thread's until it is counted.
  v->scale = sws_getCachedContext(v->scale, frame->width, frame->height, frame->format, v->width, v->height,
                                  AV_PIX_FMT_RGBA, SWS_FAST_BILINEAR, NULL, NULL, NULL);
  if (!v->scale) return;
  uint8_t *to[4] = {v->frames[slot]};
  int stride[4] = {v->width * 4};
  sws_scale(v->scale, (const uint8_t *const *)frame->data, frame->linesize, 0, frame->height, to, stride);

  pthread_mutex_lock(&v->lock);
  v->times[slot] = at;
  v->count++;
  pthread_cond_broadcast(&v->changed);
  pthread_mutex_unlock(&v->lock);
}

static void hear(wv *v, const AVFrame *frame) {
  if (time_of(v, v->audio_stream, frame) < v->from_ms - 20) return;
  if (!v->resample) {
    AVChannelLayout stereo = AV_CHANNEL_LAYOUT_STEREO;
    if (swr_alloc_set_opts2(&v->resample, &stereo, AV_SAMPLE_FMT_S16, RATE, &frame->ch_layout, frame->format,
                            frame->sample_rate, 0, NULL) < 0 ||
        swr_init(v->resample) < 0) {
      swr_free(&v->resample);
      return;
    }
  }
  int room = swr_get_out_samples(v->resample, frame->nb_samples);
  if (room <= 0) return;
  int16_t *converted = malloc((size_t)room * 4);
  if (!converted) return;
  uint8_t *out = (uint8_t *)converted;
  int got = swr_convert(v->resample, &out, room, (const uint8_t **)frame->extended_data, frame->nb_samples);
  for (int done = 0; done < got;) {
    pthread_mutex_lock(&v->lock);
    while (v->sound_count == SOUND && !v->quit) pthread_cond_wait(&v->changed, &v->lock);
    if (v->quit) {
      pthread_mutex_unlock(&v->lock);
      break;
    }
    size_t tail = (v->sound_head + v->sound_count) % SOUND;
    size_t n = got - done;
    if (n > SOUND - v->sound_count) n = SOUND - v->sound_count;
    if (n > SOUND - tail) n = SOUND - tail;
    memcpy(v->sound + tail * 2, converted + done * 2, n * 4);
    v->sound_count += n;
    done += (int)n;
    pthread_mutex_unlock(&v->lock);
  }
  free(converted);
}

static void decode(wv *v, AVCodecContext *codec, queue *q, void (*use)(wv *, const AVFrame *)) {
  AVFrame *frame = av_frame_alloc();
  while (frame && !quitting(v)) {
    AVPacket *packet = queue_take(v, q);
    if (!packet && quitting(v)) break;
    // No packet left means the end: a NULL one drains the decoder.
    avcodec_send_packet(codec, packet);
    while (avcodec_receive_frame(codec, frame) >= 0 && !quitting(v)) {
      use(v, frame);
      av_frame_unref(frame);
    }
    if (!packet) break;
    av_packet_free(&packet);
  }
  av_frame_free(&frame);
}

static void *decode_video(void *opaque) {
  wv *v = opaque;
  decode(v, v->video, &v->pictures, show);
  pthread_mutex_lock(&v->lock);
  v->video_done = 1;
  pthread_mutex_unlock(&v->lock);
  return NULL;
}

static void *decode_audio(void *opaque) {
  wv *v = opaque;
  decode(v, v->audio, &v->sounds, hear);
  pthread_mutex_lock(&v->lock);
  v->audio_done = 1;
  pthread_mutex_unlock(&v->lock);
  return NULL;
}

static void start(wv *v) {
  v->quit = v->ended = 0;
  v->video_done = !v->video;
  v->audio_done = !v->audio;
  pthread_create(&v->reader, NULL, read_packets, v);
  if (v->video) pthread_create(&v->video_thread, NULL, decode_video, v);
  if (v->audio) pthread_create(&v->audio_thread, NULL, decode_audio, v);
  v->running = 1;
}

static void stop(wv *v) {
  if (!v->running) return;
  pthread_mutex_lock(&v->lock);
  v->quit = 1;
  pthread_cond_broadcast(&v->changed);
  pthread_mutex_unlock(&v->lock);
  pthread_join(v->reader, NULL);
  if (v->video) pthread_join(v->video_thread, NULL);
  if (v->audio) pthread_join(v->audio_thread, NULL);
  v->running = 0;
  queue_clear(&v->pictures);
  queue_clear(&v->sounds);
  v->head = v->count = 0;
  v->sound_head = v->sound_count = 0;
}

static AVCodecContext *open_decoder(AVFormatContext *format, int stream, int threads) {
  const AVCodecParameters *p = format->streams[stream]->codecpar;
  const AVCodec *codec = avcodec_find_decoder(p->codec_id);
  if (!codec) return NULL;
  AVCodecContext *context = avcodec_alloc_context3(codec);
  if (!context) return NULL;
  context->thread_count = threads;
  if (avcodec_parameters_to_context(context, p) < 0 || avcodec_open2(context, codec, NULL) < 0) {
    avcodec_free_context(&context);
  }
  return context;
}

EXPORT void wv_close(wv *v) {
  if (!v) return;
  stop(v);
  avcodec_free_context(&v->video);
  avcodec_free_context(&v->audio);
  avformat_close_input(&v->format);
  sws_freeContext(v->scale);
  swr_free(&v->resample);
  for (int i = 0; i < FRAMES; i++) free(v->frames[i]);
  free(v->sound);
  pthread_mutex_destroy(&v->lock);
  pthread_cond_destroy(&v->changed);
  free(v);
}

// Opens a file or address and starts decoding it, with pictures that fit in
// max_width by max_height. NULL when there is nothing in it to play.
EXPORT wv *wv_open(const char *location, int max_width, int max_height) {
  wv *v = calloc(1, sizeof *v);
  if (!v) return NULL;
  pthread_mutex_init(&v->lock, NULL);
  pthread_cond_init(&v->changed, NULL);
  v->format = avformat_alloc_context();
  if (!v->format) goto failed;
  v->format->interrupt_callback = (AVIOInterruptCB){interrupted, v};
  if (avformat_open_input(&v->format, location, NULL, NULL) < 0) goto failed;
  if (avformat_find_stream_info(v->format, NULL) < 0) goto failed;

  v->video_stream = av_find_best_stream(v->format, AVMEDIA_TYPE_VIDEO, -1, -1, NULL, 0);
  // An audio file's cover is not a video.
  if (v->video_stream >= 0 && v->format->streams[v->video_stream]->disposition & AV_DISPOSITION_ATTACHED_PIC) {
    v->video_stream = -1;
  }
  v->audio_stream = av_find_best_stream(v->format, AVMEDIA_TYPE_AUDIO, -1, v->video_stream, NULL, 0);
  if (v->video_stream >= 0) v->video = open_decoder(v->format, v->video_stream, 2);
  if (v->audio_stream >= 0) v->audio = open_decoder(v->format, v->audio_stream, 1);
  if (!v->video && !v->audio) goto failed;

  if (v->video) {
    int w = v->video->width, h = v->video->height;
    if (w <= 0 || h <= 0) goto failed;
    double fit = 1;
    if (w > max_width) fit = (double)max_width / w;
    if (h * fit > max_height) fit = (double)max_height / h;
    v->width = (int)(w * fit) & ~1;
    v->height = (int)(h * fit) & ~1;
    if (v->width < 2 || v->height < 2) goto failed;
    for (int i = 0; i < FRAMES; i++) {
      // swscale may write a little past a row.
      v->frames[i] = malloc((size_t)v->width * v->height * 4 + 64);
      if (!v->frames[i]) goto failed;
    }
  }
  v->sound = malloc((size_t)SOUND * 4);
  if (!v->sound) goto failed;
  start(v);
  return v;
failed:
  wv_close(v);
  return NULL;
}

// The length in milliseconds (0 when the file does not say), the size of the
// picture as the file has it and as it is handed out (0 with no picture), and
// whether there is sound.
EXPORT void wv_info(wv *v, int64_t *out) {
  out[0] = v->format->duration == AV_NOPTS_VALUE ? 0 : v->format->duration / (AV_TIME_BASE / 1000);
  double wide = 1;
  if (v->video) {
    AVRational aspect = av_guess_sample_aspect_ratio(v->format, v->format->streams[v->video_stream], NULL);
    if (aspect.num > 0 && aspect.den > 0) wide = av_q2d(aspect);
  }
  out[1] = v->video ? (int64_t)(v->video->width * wide + 0.5) : 0;
  out[2] = v->video ? v->video->height : 0;
  out[3] = v->video ? v->width : 0;
  out[4] = v->video ? v->height : 0;
  out[5] = v->audio != NULL;
}

// Copies the picture due at clock_ms into out and returns its time, or -1
// when there is no new one.
EXPORT int64_t wv_video(wv *v, int64_t clock_ms, uint8_t *out) {
  int64_t at = -1;
  pthread_mutex_lock(&v->lock);
  v->clock_ms = clock_ms;
  // Of the pictures that are due, only the newest matters.
  while (v->count > 1 && v->times[(v->head + 1) % FRAMES] <= clock_ms) {
    v->head = (v->head + 1) % FRAMES;
    v->count--;
  }
  if (v->count && v->times[v->head] <= clock_ms + 5) {
    at = v->times[v->head];
    memcpy(out, v->frames[v->head], (size_t)v->width * v->height * 4);
    v->head = (v->head + 1) % FRAMES;
    v->count--;
  }
  pthread_cond_broadcast(&v->changed);
  pthread_mutex_unlock(&v->lock);
  return at;
}

// Copies up to max sample frames of sound into out and returns how many; -1
// once all of it has been taken.
EXPORT int wv_audio(wv *v, int16_t *out, int max) {
  pthread_mutex_lock(&v->lock);
  size_t n = v->sound_count;
  if (n > (size_t)max) n = max;
  if (n > SOUND - v->sound_head) n = SOUND - v->sound_head;
  memcpy(out, v->sound + v->sound_head * 2, n * 4);
  v->sound_head = (v->sound_head + n) % SOUND;
  v->sound_count -= n;
  int result = !n && v->audio_done ? -1 : (int)n;
  pthread_cond_broadcast(&v->changed);
  pthread_mutex_unlock(&v->lock);
  return result;
}

// Whether every picture has been decoded and taken.
EXPORT int wv_video_finished(wv *v) {
  pthread_mutex_lock(&v->lock);
  int finished = v->video_done && !v->count;
  pthread_mutex_unlock(&v->lock);
  return finished;
}

// Carries on from position_ms.
EXPORT void wv_seek(wv *v, int64_t position_ms) {
  stop(v);
  int64_t at = position_ms * (AV_TIME_BASE / 1000);
  if (v->format->start_time != AV_NOPTS_VALUE) at += v->format->start_time;
  if (v->format->pb) {
    v->format->pb->error = 0;
    v->format->pb->eof_reached = 0;
  }
  av_seek_frame(v->format, -1, at, AVSEEK_FLAG_BACKWARD);
  if (v->video) avcodec_flush_buffers(v->video);
  if (v->audio) avcodec_flush_buffers(v->audio);
  swr_free(&v->resample);
  v->from_ms = v->clock_ms = position_ms;
  start(v);
}
