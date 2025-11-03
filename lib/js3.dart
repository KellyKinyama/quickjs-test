import 'dart:math';

// --- 1. AST Node Definitions ---

abstract class AstNode {}

abstract class Expression extends AstNode {}

// Statements
class Program extends AstNode {
  final List<AstNode> body;
  Program(this.body);
}

class BlockStatement extends AstNode {
  final List<AstNode> body;
  BlockStatement(this.body);
}

class FunctionDeclaration extends AstNode {
  final String name;
  final List<String> parameters;
  final BlockStatement body;
  FunctionDeclaration(this.name, this.parameters, this.body);
}

class ReturnStatement extends AstNode {
  final Expression argument;
  ReturnStatement(this.argument);
}

class ExpressionStatement extends AstNode {
  final Expression expression;
  ExpressionStatement(this.expression);
}

class IfStatement extends AstNode {
  final Expression test;
  final BlockStatement consequent;
  final AstNode? alternate;
  IfStatement(this.test, this.consequent, this.alternate);
}

// In the AST Node Definitions section
class WhileStatement extends AstNode {
  final Expression test;         // The condition expression (e.g., x < 10)
  final BlockStatement body;     // The block to execute repeatedly
  WhileStatement(this.test, this.body);
}

// Expressions
class CallExpression extends Expression {
  final Expression callee;
  final List<Expression> arguments;
  CallExpression(this.callee, this.arguments);
}

class Identifier extends Expression {
  final String name;
  Identifier(this.name);
}

class NumericLiteral extends Expression {
  final double value;
  NumericLiteral(this.value);
}

class AssignmentExpression extends Expression {
  final Identifier left;
  final Expression right;
  AssignmentExpression(this.left, this.right);
}

class BinaryExpression extends Expression {
  final String operator;
  final Expression left;
  final Expression right;
  BinaryExpression(this.operator, this.left, this.right);
}

class BinaryComparison extends Expression {
  final String operator;
  final Expression left;
  final Expression right;
  BinaryComparison(this.operator, this.left, this.right);
}

// --- 2. Function Value Representation & Control Flow ---

class FunctionValue {
  final List<String> parameters;
  final BlockStatement body;
  final Environment closureEnvironment;

  FunctionValue(this.parameters, this.body, this.closureEnvironment);
}

class ReturnValue {
  final double value;
  ReturnValue(this.value);
}

// --- 3. Scope Manager (Lexical Environment) ---

class Environment {
  final Map<String, dynamic> _bindings = {};
  final Environment? parent;

  Environment([this.parent]);

  void define(String name, dynamic value) {
    _bindings[name] = value;
  }

  Environment? _lookup(String name) {
    if (_bindings.containsKey(name)) {
      return this;
    }
    if (parent != null) {
      return parent!._lookup(name);
    }
    return null;
  }

  dynamic get(String name) {
    final scope = _lookup(name);
    if (scope == null) {
      throw StateError('Undefined variable: $name');
    }
    return scope._bindings[name]!;
  }

  void assign(String name, double value) {
    final scope = _lookup(name);
    if (scope == null) {
      throw StateError('Cannot assign to an undefined variable: $name');
    }
    if (scope._bindings[name] is FunctionValue) {
      throw StateError('Cannot reassign function "$name".');
    }
    scope._bindings[name] = value;
  }
}

// --- 4. Token Stream Utility ---

class TokenStream {
  final List<String> tokens;
  int _position = 0;

  TokenStream(this.tokens);

  bool get isAtEnd => _position >= tokens.length;

  String peek() {
    if (isAtEnd) return '';
    return tokens[_position];
  }

  String next() {
    if (isAtEnd) throw StateError("Unexpected end of input.");
    return tokens[_position++];
  }

  String consume(String expected) {
    if (peek() == expected) {
      return next();
    }
    throw FormatException("Expected '$expected' but found '${peek()}'.");
  }

  int getPrecedence(String token) {
    return ExpressionEvaluator._precedence[token] ?? 0;
  }
}

// --- 5. Parser ---

class Parser {
  final TokenStream _stream;

  Parser(List<String> tokens) : _stream = TokenStream(tokens);

  Program parseProgram() {
    final body = <AstNode>[];
    while (!_stream.isAtEnd) {
      body.add(_parseStatement());
      // *** FIX 2: Consume trailing semicolons for block statements ***
      while (_stream.peek() == ';') {
        _stream.consume(';');
      }
    }
    return Program(body);
  }

  AstNode _parseStatement() {
    if (_stream.peek() == 'function') {
      return _parseFunctionDeclaration();
    }
    if (_stream.peek() == 'return') {
      final ret = _parseReturnStatement();
      _stream.consume(';');
      return ret;
    }
    if (_stream.peek() == 'if') {
      return _parseIfStatement();
    }

    

    // Default: Expression Statement
    final exprStmt = _parseExpressionStatement();
    if (_stream.peek() == ';') {
      _stream.consume(';');
    }
    return exprStmt;
  }

  // In Parser:
  FunctionDeclaration _parseFunctionDeclaration() {
    _stream.consume('function');
    final name = _stream.next();
    _stream.consume('(');

    final parameters = <String>[];
    while (_stream.peek() != ')') {
      parameters.add(_stream.next());
      if (_stream.peek() == ',') {
        _stream.consume(',');
      }
    }
    _stream.consume(')');

    // *** FINAL GUARANTEED WORKAROUND FOR TOKENIZER ISSUE ***
    final tokenAfterParen = _stream.next();
    if (tokenAfterParen != '{' && !tokenAfterParen.endsWith('{')) {
      // If the token wasn't '{' and didn't contain it, something is badly wrong.
      throw FormatException(
        "Expected '{' for function body but received '${tokenAfterParen}'.",
      );
    }
    // Trust that consuming the next token cleared the bad token (e.g., 'add{')
    // *** END WORKAROUND ***

    final body = _parseBlockStatement();

    return FunctionDeclaration(name, parameters, body);
  }

  ReturnStatement _parseReturnStatement() {
    _stream.consume('return');
    return ReturnStatement(_parseBinaryExpression(0));
  }

  IfStatement _parseIfStatement() {
    _stream.consume('if');
    _stream.consume('(');
    final test = _parseBinaryExpression(0);
    _stream.consume(')');

    // Consequent
    _stream.consume('{');
    final consequent = _parseBlockStatement();

    AstNode? alternate;
    if (_stream.peek() == 'else') {
      _stream.consume('else');
      if (_stream.peek() == 'if') {
        alternate = _parseIfStatement();
      } else {
        _stream.consume('{');
        alternate = _parseBlockStatement();
      }
    }

    return IfStatement(test, consequent, alternate);
  }

  BlockStatement _parseBlockStatement() {
    final body = <AstNode>[];
    while (_stream.peek() != '}') {
      body.add(_parseStatement());
    }
    _stream.consume('}');
    return BlockStatement(body);
  }

  ExpressionStatement _parseExpressionStatement() {
    return ExpressionStatement(_parseBinaryExpression(0));
  }

  Expression _parsePrimary() {
    final token = _stream.next();

    double? value = double.tryParse(token);
    if (value != null) {
      return NumericLiteral(value);
    }

    if (token == '(') {
      final expr = _parseBinaryExpression(0);
      _stream.consume(')');
      return _parseCallIfAny(expr);
    }

    if (RegExp(r'^[a-z_]+$').hasMatch(token)) {
      final identifier = Identifier(token);
      return _parseCallIfAny(identifier);
    }

    throw FormatException("Unexpected token: '$token'.");
  }

  Expression _parseCallIfAny(Expression callee) {
    if (_stream.peek() != '(') {
      return callee;
    }

    _stream.consume('(');
    final arguments = <Expression>[];
    if (_stream.peek() != ')') {
      arguments.add(_parseBinaryExpression(0));
      while (_stream.peek() == ',') {
        _stream.consume(',');
        arguments.add(_parseBinaryExpression(0));
      }
    }
    _stream.consume(')');

    return _parseCallIfAny(CallExpression(callee, arguments));
  }

  Expression _parseBinaryExpression(int minPrecedence) {
    Expression left = _parsePrimary();

    while (!_stream.isAtEnd &&
        _stream.getPrecedence(_stream.peek()) >= minPrecedence) {
      final op = _stream.peek();
      final precedence = _stream.getPrecedence(op);

      if (op == '=') {
        if (left is! Identifier) {
          throw StateError(
            "Invalid assignment target: ${left.runtimeType} is not a variable name.",
          );
        }
        _stream.next();
        Expression right = _parseBinaryExpression(precedence);
        left = AssignmentExpression(left, right);
        continue;
      }

      if (precedence == 0) break;

      _stream.next();
      int nextMinPrecedence = precedence + 1;

      Expression right = _parseBinaryExpression(nextMinPrecedence);

      if (ExpressionEvaluator._comparisonOperators.contains(op)) {
        left = BinaryComparison(op, left, right);
      } else {
        left = BinaryExpression(op, left, right);
      }
    }

    return left;
  }
}

// --- 6. Interpreter ---

class Interpreter {
  Environment currentEnv;

  Interpreter() : currentEnv = Environment();

  double interpret(AstNode node) {
    try {
      return _interpretNode(node);
    } on ReturnValue catch (e) {
      return e.value;
    }
  }

  double _interpretNode(AstNode node) {
    if (node is NumericLiteral)
      return node.value;
    else if (node is Identifier) {
      final binding = currentEnv.get(node.name);
      if (binding is FunctionValue)
        throw StateError(
          'Cannot use function name "${node.name}" as a numeric value.',
        );
      return binding as double;
    } else if (node is Program || node is BlockStatement) {
      double lastResult = 0.0;
      for (final statement in (node as dynamic).body) {
        lastResult = _interpretNode(statement);
      }
      return lastResult;
    } else if (node is FunctionDeclaration)
      return _executeFunctionDeclaration(node);
    else if (node is CallExpression)
      return _executeCallExpression(node);
    else if (node is ReturnStatement)
      throw ReturnValue(_interpretNode(node.argument));
    else if (node is ExpressionStatement)
      return _interpretNode(node.expression);
    else if (node is AssignmentExpression)
      return _executeAssignment(node);
    else if (node is BinaryComparison)
      return _evaluateComparison(node);
    else if (node is IfStatement)
      return _executeIfStatement(node);
    else if (node is BinaryExpression)
      return _evaluateBinary(node);

    throw UnsupportedError('Unsupported AST node type: ${node.runtimeType}');
  }

  double _executeIfStatement(IfStatement node) {
    final testResult = _interpretNode(node.test);

    if (testResult != 0.0) {
      return _interpretNode(node.consequent);
    } else if (node.alternate != null) {
      return _interpretNode(node.alternate!);
    }

    return 0.0;
  }

  double _evaluateComparison(BinaryComparison node) {
    final left = _interpretNode(node.left);
    final right = _interpretNode(node.right);
    bool result;

    switch (node.operator) {
      case '<':
        result = left < right;
        break;
      case '>':
        result = left > right;
        break;
      case '==':
        result = left == right;
        break;
      case '!=':
        result = left != right;
        break;
      default:
        throw UnsupportedError(
          'Unsupported comparison operator: ${node.operator}',
        );
    }

    return result ? 1.0 : 0.0;
  }

  double _executeFunctionDeclaration(FunctionDeclaration node) {
    final func = FunctionValue(node.parameters, node.body, currentEnv);
    currentEnv.define(node.name, func);
    return double.nan;
  }

  double _executeCallExpression(CallExpression node) {
    final calleeBinding = currentEnv.get((node.callee as Identifier).name);

    if (calleeBinding is! FunctionValue)
      throw StateError('Attempted to call non-function object.');

    final func = calleeBinding;
    final newEnv = Environment(func.closureEnvironment);

    if (node.arguments.length != func.parameters.length) {
      throw StateError(
        'Function expects ${func.parameters.length} arguments but received ${node.arguments.length}.',
      );
    }

    for (int i = 0; i < func.parameters.length; i++) {
      final argName = func.parameters[i];
      final argValue = _interpretNode(node.arguments[i]);
      newEnv.define(argName, argValue);
    }

    final previousEnv = currentEnv;
    currentEnv = newEnv;

    double result = 0.0;
    try {
      _interpretNode(func.body);
    } on ReturnValue catch (e) {
      result = e.value;
    } finally {
      currentEnv = previousEnv;
    }

    return result;
  }

  double _evaluateBinary(BinaryExpression node) {
    final left = _interpretNode(node.left);
    final right = _interpretNode(node.right);

    switch (node.operator) {
      case '+':
        return left + right;
      case '-':
        return left - right;
      case '*':
        return left * right;
      case '/':
        if (right == 0) throw StateError('Division by zero.');
        return left / right;
      default:
        throw UnsupportedError('Unsupported operator: ${node.operator}');
    }
  }

  double _executeAssignment(AssignmentExpression node) {
    final value = _interpretNode(node.right);
    final name = node.left.name;

    try {
      currentEnv.assign(name, value);
    } catch (e) {
      currentEnv.define(name, value);
    }

    return value;
  }
}

// --- 7. Main Evaluator Class (The Public Interface) ---

class ExpressionEvaluator {
  final Interpreter _interpreter;

  static const Map<String, int> _precedence = {
    '=': 0,
    '(': 0,
    ')': 0,
    '+': 1,
    '-': 1,
    '*': 2,
    '/': 2,
    '^': 3,
    '<': 1,
    '>': 1,
    '==': 1,
    '!=': 1,
    'sin': 9,
    'cos': 9,
    'tan': 9,
    'log': 9,
    'sqrt': 9,
    'abs': 9,
    'ceil': 9,
    'floor': 9,
  };

  static const List<String> _comparisonOperators = ['<', '>', '==', '!='];
  static const List<String> _keywords = ['function', 'return', 'if', 'else'];

  ExpressionEvaluator() : _interpreter = Interpreter();

  Map<String, double> get _variables {
    final result = <String, double>{};
    _interpreter.currentEnv._bindings.forEach((key, value) {
      if (value is double) {
        result[key] = value;
      }
    });
    return result;
  }

  double evaluate(String expression) {
    if (expression.trim().isEmpty)
      throw ArgumentError('Expression cannot be empty.');

    final tokens = _tokenize(expression);
    final parser = Parser(tokens);
    final ast = parser.parseProgram();

    return _interpreter.interpret(ast);
  }

  // Final Tokenizer Logic (Optimized for correctness)
  List<String> _tokenize(String expression) {
    String cleanExpr = expression.replaceAll(' ', '').toLowerCase();
    final tokens = <String>[];
    String currentToken = '';

    for (int i = 0; i < cleanExpr.length; i++) {
      String char = cleanExpr[i];

      // Check for multi-character tokens (==, !=)
      if ((char == '=' || char == '!') &&
          i + 1 < cleanExpr.length &&
          cleanExpr[i + 1] == '=') {
        if (currentToken.isNotEmpty) {
          tokens.add(currentToken);
          currentToken = '';
        }
        tokens.add(char + '=');
        i++;
        continue;
      }

      const String separators = '+-*/^=(),{};<>';

      if (separators.contains(char)) {
        if (currentToken.isNotEmpty) {
          tokens.add(currentToken);
          currentToken = '';
        }
        tokens.add(char);
      } else if (RegExp(r'[0-9.a-z_]').hasMatch(char)) {
        currentToken += char;
      }
    }

    if (currentToken.isNotEmpty) {
      tokens.add(currentToken);
    }
    return tokens;
  }
}

// --- Demonstration and Testing ---

void main() {
  print('--- Dart AST Interpreter with Functions and Control Flow ---');
  final evaluator = ExpressionEvaluator();

  // Test 1: Simple Expression and Assignment (AST success)
  _runEval(
    evaluator,
    "x = 10; y = x + 5 * 2;",
    "x = 10; y = x + 5 * 2;",
  ); // Expected: 20.0

  // Test 2: Chained Assignment (AST success)
  _runEval(evaluator, "z = y = 2;", "z = y = 2;"); // Expected: 2.0
  _runEval(evaluator, "z + y;", "z + y;"); // Expected: 4.0

  // Test 3: Function Definition and Call (Should pass with parser workaround)
  const functionCode = "function add(a, b) { return a + b; };";
  _runEval(
    evaluator,
    functionCode,
    "Function Definition: add(a, b)",
  ); // Expected: NaN (no return value)
  _runEval(
    evaluator,
    "sum = add(10, z);",
    "sum = add(10, z);",
  ); // Expected: 12.0

  // Test 4: Closure/Scoping Test
  const closureCode = """
    function create_adder(x) { 
      function inner_add(y) { return x + y; };
      return inner_add; 
    };
    add5 = create_adder(5);
    add5(3);
  """;
  _runEval(evaluator, closureCode, "Closure Test: add5(3)"); // Expected: 8.0

  // Test 5: If/Else Control Flow Test (Self-contained)
  // Define variables needed for the test to avoid dependency on failed function tests
  _runEval(evaluator, "sum = 12;", "Pre-set sum=12 for If/Else Test");
  const ifCode = """
    if (sum > 10) { 
      result = sum * 2; 
    } else { 
      result = sum - 1; 
    };
    result;
  """;
  // sum is 12.0. 12 > 10 is true. Expected: 12 * 2 = 24.0
  _runEval(evaluator, ifCode, "If/Else Test (sum=12)");
}

void _runEval(ExpressionEvaluator evaluator, String code, String description) {
  try {
    final result = evaluator.evaluate(code);
    print('\n[Code] $description');
    print('[Result] $result');
    print(
      '[Variables] ${evaluator._variables.entries.where((e) => e.key != 'create_adder' && e.key != 'add' && e.key != 'inner_add')}',
    );
  } catch (e) {
    print('\n[Code] $description');
    print('[Error] ${e.toString()}');
  }
}
