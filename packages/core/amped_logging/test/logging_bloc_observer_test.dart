import "package:amped_logging/amped_logging.dart";
import "package:bloc/bloc.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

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
    memory = MemoryInterface();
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
