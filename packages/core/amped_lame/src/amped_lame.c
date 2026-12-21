// A small, flat face on LAME for Dart: open an encoder, feed it PCM, take
// the MP3 frames, close it. Every function returns a negative number on
// failure, as LAME does.

#include <stddef.h>
#include <stdint.h>

#include "lame.h"

#if defined(_WIN32)
#define AMPED_LAME_EXPORT __declspec(dllexport)
#else
#define AMPED_LAME_EXPORT __attribute__((visibility("default")))
#endif

// Opens an encoder for 16-bit audio at sample_rate with `channels` channels.
// vbr 0: constant bitrate of `value` kbps. vbr 1: variable bitrate at
// quality `value` (0 best and largest, 9 smallest). Returns NULL on failure.
AMPED_LAME_EXPORT void *amped_lame_open(int sample_rate, int channels, int vbr,
                                        int value) {
  lame_global_flags *flags = lame_init();
  if (flags == NULL) return NULL;
  lame_set_in_samplerate(flags, sample_rate);
  lame_set_num_channels(flags, channels);
  lame_set_quality(flags, 2);
  if (vbr) {
    lame_set_VBR(flags, vbr_mtrh);
    lame_set_VBR_q(flags, value);
  } else {
    lame_set_VBR(flags, vbr_off);
    lame_set_brate(flags, value);
  }
  if (lame_init_params(flags) < 0) {
    lame_close(flags);
    return NULL;
  }
  return flags;
}

// Encodes `samples` frames of each channel; out needs 1.25 * samples + 7200
// bytes. Returns the bytes written.
AMPED_LAME_EXPORT int amped_lame_encode(void *handle, const int16_t *left,
                                        const int16_t *right, int samples,
                                        uint8_t *out, int out_size) {
  return lame_encode_buffer((lame_global_flags *)handle, left, right, samples,
                            out, out_size);
}

// Writes the frames still held when the audio ends.
AMPED_LAME_EXPORT int amped_lame_flush(void *handle, uint8_t *out,
                                       int out_size) {
  return lame_encode_flush((lame_global_flags *)handle, out, out_size);
}

// Writes the Xing/Info frame that goes over the first frame of the file once
// all of it is encoded, so players know its length. Returns the bytes
// written, or the size needed when out_size is too small.
AMPED_LAME_EXPORT size_t amped_lame_tag(void *handle, uint8_t *out,
                                        size_t out_size) {
  return lame_get_lametag_frame((lame_global_flags *)handle, out, out_size);
}

AMPED_LAME_EXPORT void amped_lame_close(void *handle) {
  lame_close((lame_global_flags *)handle);
}
