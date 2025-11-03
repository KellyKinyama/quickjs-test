import 'package:quickjs/quickjs.dart';
import 'dart:async'; // Already imported implicitly by the package's definitions

// The main asynchronous function to demonstrate QuickJS usage
Future<void> main() async {
  // 1. Create the Manager
  // This starts a dedicated background Isolate to handle all JS execution.
  print('✨ Initializing JsEngineManager...');
  final manager = await JsEngineManager.create(
    verbose: true, // Recommended for debugging
  );

  JsEngine? engine;
  try {
    // 2. Create an Engine Instance
    // This creates an isolated JS environment (context) within the Isolate.
    engine = await manager.createEngine('main_script.js');
    print('✅ Engine created successfully (ID: ${engine})');

    // 3. Register a Dart-to-JS Bridge Function
    // This Dart function will be callable as 'logFromJs' inside the JS code.
    engine.registerBridge('logFromJs', (Map<String, dynamic> data) {
      final message = data['message'] ?? 'No message provided';
      print('<- DART: Received JS notification: "$message"');
    });

    // 4. Evaluate JavaScript Code
    final jsCode = """
      // JS code calls the Dart function 'logFromJs'
      logFromJs({ message: "Starting calculation in JS" });
      
      const a = 50;
      const b = 150;
      let result = a + b;
      
      logFromJs({ message: "Result is " + result });
      
      // The final expression's value (200) is returned to Dart
      result; 
    """;

    print('\n➡️ Evaluating JavaScript...');
    final result = await engine.eval(jsCode);

    // 5. Handle the Result
    print('\nJS Evaluation Complete:');
    print('  Result Value: ${result}');
    print(
      '  Stdout (from JS console.log, if supported): ${result.stdout ?? "N/A"}',
    );

    // Demonstrate error handling
    try {
      print('\n➡️ Evaluating error-causing JavaScript...');
      await engine.eval("throw new Error('Intentional error from JS');");
    } on Exception catch (e) {
      print('❌ Caught expected error from JS: $e');
    }
  } catch (e) {
    print('FATAL ERROR during QuickJS operation: $e');
  } finally {
    // 6. Dispose of Resources (Crucial for FFI and Isolate management)
    if (engine != null) {
      await engine.dispose();
      print('\nEngine disposed.');
    }
    await manager.dispose();
    print('Manager and background Isolate disposed. Application finished.');
  }
}
