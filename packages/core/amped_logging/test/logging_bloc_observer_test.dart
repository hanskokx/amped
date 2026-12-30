import "package:amped_logging/amped_logging.dart";
import "package:bloc/bloc.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

part "logging_bloc_observer_test.mapper.dart";

enum Step { form, done }

@MappableClass()
class FormValues with FormValuesMappable {
  const FormValues({
    this.password = "",
    this.progress = 0,
    this.busy = false,
    this.step = Step.form,
    this.error,
  });

  final String password;
  final double progress;
  final bool busy;
  final Step step;
  final String? error;
}

class _Form extends Cubit<FormValues> {
  _Form() : super(const FormValues());

  void show(FormValues values) => emit(values);
}

sealed class _Event {
  const _Event();
}

class _Submit extends _Event {
  const _Submit(this.password);

  final String password;

  @override
  String toString() => password;
}

class _Retype extends _Event {
  const _Retype(this.password);

  final String password;
}

class _Dragged extends _Event implements ContinuousEvent {
  const _Dragged();
}

class _Fail extends _Event {
  const _Fail();
}

sealed class _State {
  const _State(this.password);

  final String password;

  @override
  String toString() => password;
}

class _SignedOut extends _State {
  const _SignedOut(super.password);
}

class _SignedIn extends _State {
  const _SignedIn(super.password);
}

class _Login extends Bloc<_Event, _State> {
  _Login() : super(const _SignedOut("")) {
    on<_Submit>((event, emit) => emit(_SignedIn(event.password)));
    on<_Retype>((event, emit) => emit(_SignedOut(event.password)));
    on<_Dragged>((event, emit) {});
    on<_Fail>(
      (event, emit) => addError(
        StateError("refused, token=abc123"),
        StackTrace.fromString("#0 signIn"),
      ),
    );
  }
}

void main() {
  late MemoryInterface memory;
  late _Login bloc;
  late BlocObserver previous;

  setUp(() async {
    previous = Bloc.observer;
    Bloc.observer = const LoggingBlocObserver();
    Arcane.logger.reset();
    memory = MemoryInterface(now: DateTime.now);
    await Arcane.logger.registerInterface(memory);
    bloc = _Login();
  });

  tearDown(() async {
    await bloc.close();
    Bloc.observer = previous;
    Arcane.logger.reset();
  });

  test(
    "events and state changes are logged by type, never by content",
    () async {
      bloc.add(const _Submit("hunter2"));
      await bloc.stream.first;
      expect(memory.text, contains("A Bloc received an event"));
      expect(memory.text, contains('"bloc": "_Login"'));
      expect(memory.text, contains('"event": "_Submit"'));
      expect(memory.text, contains("A Bloc changed state"));
      expect(memory.text, contains('"from": "_SignedOut"'));
      expect(memory.text, contains('"to": "_SignedIn"'));
      expect(memory.text, isNot(contains("hunter2")));
    },
  );

  test("a change that keeps the state's type is not logged", () async {
    bloc.add(const _Retype("hunter2"));
    await bloc.stream.first;
    expect(memory.text, contains('"event": "_Retype"'));
    expect(memory.text, isNot(contains("A Bloc changed state")));
  });

  test("a continuous event is not logged", () async {
    bloc.add(const _Dragged());
    await pumpEventQueue();
    expect(memory.text, isEmpty);
  });

  // First to use the mapper: nothing here has registered it.
  test("the first change of a fresh Bloc names its flags and enums", () async {
    final form = _Form();
    addTearDown(form.close);

    form.show(
      const FormValues(busy: true, step: Step.done, error: "hunter2 refused"),
    );

    expect(memory.text, contains("A Bloc changed state"));
    expect(memory.text, contains("busy: false→true"));
    expect(memory.text, contains("step: form→done"));
    expect(memory.text, contains("error: none→set"));
    expect(memory.text, isNot(contains("hunter2")));
  });

  test("a change of text or progress only is not logged", () async {
    final form = _Form();
    addTearDown(form.close);

    form
      ..show(const FormValues(password: "hunter2"))
      ..show(const FormValues(password: "hunter22"))
      ..show(const FormValues(password: "hunter22", progress: 0.5));

    expect(memory.text, isEmpty);
  });

  test("an error in a Bloc is logged with its stack trace", () async {
    bloc.add(const _Fail());
    await pumpEventQueue();
    expect(memory.text, contains("ERROR"));
    expect(memory.text, contains("A Bloc failed"));
    expect(memory.text, contains("refused"));
    expect(memory.text, contains("#0 signIn"));
    expect(memory.text, isNot(contains("abc123")));
  });

  test("init observes every Bloc", () async {
    final originalPrint = debugPrint;
    final originalOnError = PlatformDispatcher.instance.onError;
    final originalFrameworkError = FlutterError.onError;
    addTearDown(() {
      debugPrint = originalPrint;
      PlatformDispatcher.instance.onError = originalOnError;
      FlutterError.onError = originalFrameworkError;
    });
    Bloc.observer = previous;

    await AppLogging.init();

    expect(Bloc.observer, isA<LoggingBlocObserver>());
  });
}
