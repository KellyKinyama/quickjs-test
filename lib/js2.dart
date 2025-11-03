import 'dart:math';

// --- AST Node Definitions ---

abstract class AstNode {}

// Base class for everything that resolves to a value
abstract class Expression extends AstNode {}

// --- Statements (Actions that change state) ---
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

// --- Expressions (Resolve to a value) ---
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

// --- Function Value Representation & Control Flow ---

class FunctionValue {
  final List<String> parameters;
  final BlockStatement body;
  final Environment closureEnvironment;

  FunctionValue(this.parameters, this.body, this.closureEnvironment);
}

// Custom exception to quickly unwind the call stack on a 'return' statement.
class ReturnValue {
  final double value;
  ReturnValue(this.value);
}

// --- Scope Manager (Lexical Environment) ---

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

// --- Token Stream Utility ---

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

// --- Parser ---

class Parser {
  final TokenStream _stream;

  Parser(List<String> tokens) : _stream = TokenStream(tokens);

  Program parseProgram() {
    final body = <AstNode>[];
    while (!_stream.isAtEnd) {
      body.add(_parseStatement());
    }
    return Program(body);
  }

  AstNode _parseStatement() {
    if (_stream.peek() == 'function') {
      return _parseFunctionDeclaration();
    }
    if (_stream.peek() == 'return') {
      return _parseReturnStatement();
    }
    return _parseExpressionStatement();
  }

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

    _stream.consume('{');
    final body = _parseBlockStatement();

    return FunctionDeclaration(name, parameters, body);
  }

  ReturnStatement _parseReturnStatement() {
    _stream.consume('return');
    final argument = _parseBinaryExpression(0);
    _stream.consume(';');
    return ReturnStatement(argument);
  }

  BlockStatement _parseBlockStatement() {
    final body = <AstNode>[];
    while (_stream.peek() != '}') {
      body.add(_parseStatement());
      if (_stream.peek() == ';') {
        _stream.consume(';');
      }
    }
    _stream.consume('}');
    return BlockStatement(body);
  }

  ExpressionStatement _parseExpressionStatement() {
    final expr = _parseBinaryExpression(0);
    if (_stream.peek() == ';') {
      _stream.consume(';');
    }
    return ExpressionStatement(expr);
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

      left = BinaryExpression(op, left, right);
    }

    return left;
  }
}

// --- Interpreter ---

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
    if (node is NumericLiteral) {
      return node.value;
    } else if (node is Identifier) {
      final binding = currentEnv.get(node.name);
      if (binding is FunctionValue) {
        throw StateError(
          'Cannot use function name "${node.name}" as a numeric value.',
        );
      }
      return binding as double;
    } else if (node is Program) {
      double lastResult = double.nan;
      for (final statement in node.body) {
        lastResult = _interpretNode(statement);
      }
      return lastResult;
    } else if (node is BlockStatement) {
      double lastResult = 0.0;
      for (final statement in node.body) {
        lastResult = _interpretNode(statement);
      }
      return lastResult;
    } else if (node is FunctionDeclaration) {
      return _executeFunctionDeclaration(node);
    } else if (node is CallExpression) {
      return _executeCallExpression(node);
    } else if (node is ReturnStatement) {
      throw ReturnValue(_interpretNode(node.argument));
    } else if (node is ExpressionStatement) {
      return _interpretNode(node.expression);
    } else if (node is BinaryExpression) {
      return _evaluateBinary(node);
    } else if (node is AssignmentExpression) {
      return _executeAssignment(node);
    }

    throw UnsupportedError('Unsupported AST node type: ${node.runtimeType}');
  }

  double _executeFunctionDeclaration(FunctionDeclaration node) {
    final func = FunctionValue(node.parameters, node.body, currentEnv);
    currentEnv.define(node.name, func);
    return double.nan;
  }

  double _executeCallExpression(CallExpression node) {
    final callee = currentEnv.get(
      (node.callee as Identifier).name,
    ); // Assumes callee is Identifier

    if (callee is! FunctionValue) {
      throw StateError('Attempted to call non-function object.');
    }

    final func = callee;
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

// --- Main Evaluator Class (The Public Interface) ---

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
    'sin': 9,
    'cos': 9,
    'tan': 9,
    'log': 9,
    'sqrt': 9,
    'abs': 9,
    'ceil': 9,
    'floor': 9,
  };

  static const List<String> _keywords = [
    'function',
    'return',
    'if',
    'else',
    'while',
  ];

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
    if (expression.trim().isEmpty) {
      throw ArgumentError('Expression cannot be empty.');
    }

    final tokens = _tokenize(expression);
    final parser = Parser(tokens);
    final ast = parser.parseProgram();

    return _interpreter.interpret(ast);
  }

  // --- FIX: The _tokenize method in ExpressionEvaluator ---
  List<String> _tokenize(String expression) {
    String cleanExpr = expression.replaceAll(' ', '').toLowerCase();
    final tokens = <String>[];
    String currentToken = '';

    // List of characters that must ALWAYS be their own token (separators, operators)
    const String separators = '+-*/^=(),{};';

    for (int i = 0; i < cleanExpr.length; i++) {
      String char = cleanExpr[i];

      // If the character is a separator
      if (separators.contains(char)) {
        // 1. Flush any accumulated identifier or number
        if (currentToken.isNotEmpty) {
          tokens.add(currentToken);
          currentToken = '';
        }
        // 2. Add the separator itself as a token
        tokens.add(char);
      }
      // If the character is a digit, dot, letter, or underscore (part of a multi-char token)
      else if (RegExp(r'[0-9.a-z_]').hasMatch(char)) {
        currentToken += char;
      }
      // Note: All other characters (e.g., unrecognized or ignored) are simply skipped.
    }

    // Flush the final token if we reached the end of the string
    if (currentToken.isNotEmpty) {
      tokens.add(currentToken);
    }
    return tokens;
  }
}

// --- Demonstration and Testing ---

void main() {
  print('--- Dart AST Interpreter with Functions and Scoping ---');
  final evaluator = ExpressionEvaluator();

  // Note: Since the expression evaluator now handles statements, we group related code.

  // Test 1: Simple Expression and Assignment (Solves the RPN limitations)
  _runEval(evaluator, "x = 10; y = x + 5 * 2;", "x = 10; y = x + 5 * 2;");

  // Test 2: Chained Assignment (Should now pass correctly with AST)
  _runEval(evaluator, "z = y = 2;", "z = y = 2;");
  _runEval(evaluator, "z + y;", "z + y;"); // Expected: 4.0

  // Test 3: Function Definition and Call
  const functionCode = "function add(a, b) { return a + b; };";
  _runEval(evaluator, functionCode, "Function Definition: add(a, b)");
  _runEval(
    evaluator,
    "sum = add(10, z);",
    "sum = add(10, z);",
  ); // Expected: 10 + 2 = 12.0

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
