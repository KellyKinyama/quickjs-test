import 'dart:math';

class ExpressionEvaluator {
  final Map<String, double> _variables = {};

  // --- Static Definitions ---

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
    '~': 10,
  };

  static const Map<String, double> _constants = {'pi': pi, 'e': e};
  static const List<String> _functionNames = [
    'sin',
    'cos',
    'tan',
    'log',
    'sqrt',
    'abs',
    'ceil',
    'floor',
  ];
  bool _isFunction(String token) => _functionNames.contains(token);
  bool _isBinaryOperator(String token) => ['+', '-', '*', '/'].contains(token);

  // --- Public Interface ---

  double evaluate(String expression) {
    if (expression.trim().isEmpty) {
      throw ArgumentError('Expression cannot be empty.');
    }
    final tokens = _tokenize(expression);
    final rpn = _toRpn(tokens);
    return _evaluateRpn(rpn);
  }

  // --- 1. Tokenizer (_tokenize) ---
  List<String> _tokenize(String expression) {
    String cleanExpr = expression.replaceAll(' ', '').toLowerCase();
    final tokens = <String>[];
    String currentToken = '';

    for (int i = 0; i < cleanExpr.length; i++) {
      String char = cleanExpr[i];
      if (RegExp(r'[0-9.]').hasMatch(char)) {
        currentToken += char;
      } else if (RegExp(r'[a-z_]').hasMatch(char)) {
        currentToken += char;
      } else {
        if (currentToken.isNotEmpty) {
          tokens.add(currentToken);
          currentToken = '';
        }

        if (_precedence.containsKey(char) || char == '(' || char == '=') {
          if (char == '-') {
            bool isStart = tokens.isEmpty;
            bool followsNonOperand =
                tokens.isNotEmpty &&
                (_isBinaryOperator(tokens.last) ||
                    tokens.last == '(' ||
                    _isFunction(tokens.last) ||
                    tokens.last == '~' ||
                    tokens.last == '=');
            if (isStart || followsNonOperand) {
              tokens.add('~');
              continue;
            }
          }
          tokens.add(char);
        } else {
          throw FormatException('Unrecognized character: $char');
        }
      }
    }
    if (currentToken.isNotEmpty) {
      tokens.add(currentToken);
    }
    return tokens;
  }

  // --- 2. Shunting-Yard Algorithm (_toRpn) ---
  List<String> _toRpn(List<String> tokens) {
    final output = <String>[];
    final stack = <String>[];

    for (var token in tokens) {
      if (double.tryParse(token) != null || _constants.containsKey(token)) {
        output.add(token);
      } else if (RegExp(r'^[a-z_]+$').hasMatch(token) && !_isFunction(token)) {
        output.add(token);
      } else if (_isFunction(token) || token == '~') {
        stack.add(token);
      } else if (_isBinaryOperator(token)) {
        String currentOp = token;
        int currentPrecedence = _precedence[currentOp]!;
        while (stack.isNotEmpty && stack.last != '(') {
          String top = stack.last;
          if (_isBinaryOperator(top)) {
            int topPrecedence = _precedence[top]!;
            if (topPrecedence >= currentPrecedence) {
              output.add(stack.removeLast());
            } else {
              break;
            }
          } else {
            break;
          }
        }
        stack.add(currentOp);
      } else if (token == '=') {
        // Right-associative logic: pop only if stack precedence is STRICTLY GREATER
        while (stack.isNotEmpty && stack.last != '(') {
          String top = stack.last;
          if (_precedence.containsKey(top) &&
              _precedence[top]! > _precedence[token]!) {
            output.add(stack.removeLast());
          } else {
            break;
          }
        }
        stack.add(token);
      } else if (token == '(') {
        stack.add(token);
      } else if (token == ')') {
        while (stack.isNotEmpty && stack.last != '(') {
          output.add(stack.removeLast());
        }
        if (stack.isEmpty)
          throw FormatException('Mismatched parenthesis: missing \'(\'');
        stack.removeLast();
        if (stack.isNotEmpty && _isFunction(stack.last)) {
          output.add(stack.removeLast());
        }
      } else {
        throw FormatException('Unrecognized token: $token');
      }
    }

    while (stack.isNotEmpty) {
      final top = stack.removeLast();
      if (top == '(')
        throw FormatException('Mismatched parenthesis: missing \')\'');
      output.add(top);
    }
    return output;
  }

  // --- 3. RPN Evaluator (_evaluateRpn) ---
  double _evaluateRpn(List<String> rpn) {
    final stack = <String>[];

    for (var token in rpn) {
      if (double.tryParse(token) != null) {
        stack.add(token);
      } else if (_constants.containsKey(token)) {
        stack.add(_constants[token]!.toString());
      } else if (_isFunction(token)) {
        if (stack.isEmpty)
          throw StateError('Invalid expression: Function missing operand.');
        String operandToken = stack.removeLast();
        double? operand = double.tryParse(operandToken);

        // Throws for undefined variable names like 'z'
        if (operand == null) {
          throw StateError('Undefined variable: $operandToken');
        }

        stack.add(_applyFunction(token, operand).toString());
      } else if (token == '~') {
        if (stack.isEmpty)
          throw StateError(
            'Invalid expression: Unary operator missing operand.',
          );
        double val = double.parse(stack.removeLast());
        stack.add((-val).toString());
      } else if (RegExp(r'^[a-z_]+$').hasMatch(token)) {
        // Identifier (Variable Name)
        if (_variables.containsKey(token)) {
          stack.add(_variables[token]!.toString());
        } else {
          // If undefined, push the name. Only valid if consumed by '='.
          stack.add(token);
        }
      } else if (token == '=') {
        // *** ASSIGNMENT OPERATION ***
        if (stack.length < 2) throw StateError('Invalid assignment format.');

        String rValueToken = stack.removeLast(); // R-value
        String lValueName = stack.removeLast(); // L-value

        // R-Value Resolution
        double rValue;
        double? parsedRValue = double.tryParse(rValueToken);

        if (parsedRValue != null) {
          rValue = parsedRValue;
        } else if (_variables.containsKey(rValueToken)) {
          rValue = _variables[rValueToken]!;
        } else {
          throw StateError(
            'Invalid assignment R-value: $rValueToken could not be evaluated.',
          );
        }

        // L-Value Validation (Crucial for blocking numbers as L-values)
        if (double.tryParse(lValueName) != null) {
          // Fixes the chained assignment bug when stack is polluted
          throw StateError(
            'Invalid assignment target: $lValueName is not a variable name.',
          );
        }

        if (!RegExp(r'^[a-z_]+$').hasMatch(lValueName) ||
            _isFunction(lValueName) ||
            _constants.containsKey(lValueName)) {
          throw StateError(
            'Invalid assignment target: $lValueName is not a variable name.',
          );
        }

        _variables[lValueName] = rValue;
        stack.add(rValue.toString());
      } else {
        // Binary Operator (+, -, *, /)
        if (stack.length < 2)
          throw StateError(
            'Invalid expression: Binary operator missing operands.',
          );

        String op2Token = stack.removeLast();
        String op1Token = stack.removeLast();

        double? op2 = double.tryParse(op2Token);
        double? op1 = double.tryParse(op1Token);

        if (op1 == null) throw StateError('Undefined variable: $op1Token');
        if (op2 == null) throw StateError('Undefined variable: $op2Token');

        stack.add(_applyOperator(token, op1, op2).toString());
      }
    }

    if (stack.length != 1) {
      throw StateError(
        'Invalid expression format or unhandled tokens remaining.',
      );
    }

    return double.parse(stack.single);
  }

  // --- Helper Methods (Restored missing implementations) ---

  double _applyFunction(String name, double value) {
    switch (name) {
      case 'sin':
        return sin(value);
      case 'cos':
        return cos(value);
      case 'tan':
        return tan(value);
      case 'log':
        return log(value);
      case 'sqrt':
        return sqrt(value);
      case 'abs':
        return value.abs();
      case 'ceil':
        return value.ceilToDouble();
      case 'floor':
        return value.floorToDouble();
      default:
        throw UnsupportedError('Unsupported function: $name');
    }
  }

  double _applyOperator(String operator, double op1, double op2) {
    switch (operator) {
      case '+':
        return op1 + op2;
      case '-':
        return op1 - op2;
      case '*':
        return op1 * op2;
      case '/':
        if (op2 == 0) throw StateError('Division by zero.');
        return op1 / op2;
      default:
        throw UnsupportedError('Unsupported operator: $operator');
    }
  }
}

// --- Demonstration (Test the fixes) ---

void main() {
  print('--- Dart Expression Evaluator with Variable Fixes ---');
  final evaluator = ExpressionEvaluator();

  // 1. Simple Assignment
  _runEval(evaluator, "x = 10");

  // 2. Use Variable
  _runEval(evaluator, "x * 3");

  // 3. Assignment and Complex Expression
  _runEval(evaluator, "y = x + 5 * 2");

  // 4. Chained Assignment (This should now pass with the cleanup)
  _runEval(evaluator, "z = y = 2");

  // 5. Use all variables
  _runEval(evaluator, "z + y");

  // 6. Function with Variable (z is now defined as 2.0)
  _runEval(evaluator, "ceil(sqrt(z))");

  // 7. Error: Unknown variable
  _runEval(evaluator, "k * 5");

  // 8. Error: Invalid assignment target
  _runEval(evaluator, "5 = 10");
}

void _runEval(ExpressionEvaluator evaluator, String code) {
  try {
    final result = evaluator.evaluate(code);
    print('\n[Code] $code');
    print('[Result] $result');
    print('[Variables] ${evaluator._variables}');
  } catch (e) {
    print('\n[Code] $code');
    print('[Error] ${e.toString()}');
  }
}
