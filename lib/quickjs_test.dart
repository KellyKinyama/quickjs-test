import 'dart:math';

// Note: Ensure the _precedence map is defined correctly as in the last response.
// (We will use the same precedence map here for continuity)

class ExpressionEvaluator {
  // Maps operators and functions to their precedence.
  static const Map<String, int> _precedence = {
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
    '~': 10, // Unary negation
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

  // Helper to check if a token is a binary operator (+, -, *, /)
  bool _isBinaryOperator(String token) => ['+', '-', '*', '/'].contains(token);

  double evaluate(String expression) {
    // ... (rest of evaluate remains the same)
    final tokens = _tokenize(expression);
    final rpn = _toRpn(tokens);
    return _evaluateRpn(rpn);
  }

  // --- 1. Tokenizer (_tokenize) ---
  // (Assuming _tokenize is correct and correctly uses '~' for unary minus)
  List<String> _tokenize(String expression) {
    String cleanExpr = expression.replaceAll(' ', '').toLowerCase();
    final tokens = <String>[];
    String currentToken = '';

    for (int i = 0; i < cleanExpr.length; i++) {
      String char = cleanExpr[i];

      if (RegExp(r'[0-9.]').hasMatch(char)) {
        currentToken += char;
      } else if (RegExp(r'[a-z]').hasMatch(char)) {
        currentToken += char;
      } else {
        if (currentToken.isNotEmpty) {
          tokens.add(currentToken);
          currentToken = '';
        }

        if (_precedence.containsKey(char) || char == '(' || char == ')') {
          if (char == '-') {
            bool isStart = tokens.isEmpty;
            // Check if it follows an operator, open paren, or function
            bool followsNonOperand =
                tokens.isNotEmpty &&
                (_isBinaryOperator(tokens.last) ||
                    tokens.last == '(' ||
                    _isFunction(tokens.last) ||
                    tokens.last == '~');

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

  // --- 2. Shunting-Yard Algorithm (_toRpn) - FIXED ---
  List<String> _toRpn(List<String> tokens) {
    final output = <String>[];
    final stack = <String>[];

    for (var token in tokens) {
      if (double.tryParse(token) != null || _constants.containsKey(token)) {
        // Operand (Number or Constant)
        output.add(token);
      } else if (_isFunction(token) || token == '~') {
        // Function or Unary Negation: always push to the stack
        stack.add(token);
      } else if (_isBinaryOperator(token)) {
        // Binary Operator (+, -, *, /)
        String currentOp = token;
        int currentPrecedence = _precedence[currentOp]!;

        while (stack.isNotEmpty && stack.last != '(') {
          String top = stack.last;

          // Only compare precedence against other binary operators
          if (_isBinaryOperator(top)) {
            int topPrecedence = _precedence[top]!;
            // Pop if stack operator has higher or equal precedence
            if (topPrecedence >= currentPrecedence) {
              output.add(stack.removeLast());
            } else {
              break;
            }
          } else {
            // Stop if the top is a function or unary operator (higher precedence)
            break;
          }
        }
        stack.add(currentOp);
      } else if (token == '(') {
        stack.add(token);
      } else if (token == ')') {
        while (stack.isNotEmpty && stack.last != '(') {
          output.add(stack.removeLast());
        }

        if (stack.isEmpty) {
          throw FormatException('Mismatched parenthesis: missing \'(\'');
        }
        stack.removeLast(); // Pop the '('

        // Check for and pop function after popping '('
        if (stack.isNotEmpty && _isFunction(stack.last)) {
          output.add(stack.removeLast()); // Pop the function name
        }
      } else {
        throw FormatException('Unrecognized token: $token');
      }
    }

    // Pop all remaining operators from the stack to the output
    while (stack.isNotEmpty) {
      final top = stack.removeLast();
      if (top == '(') {
        throw FormatException('Mismatched parenthesis: missing \')\'');
      }
      output.add(top);
    }

    return output;
  }

  // --- 3. RPN Evaluator (_evaluateRpn) and other helpers (kept the same) ---

  double _evaluateRpn(List<String> rpn) {
    final stack = <double>[];

    for (var token in rpn) {
      double? value = double.tryParse(token);

      if (value != null) {
        stack.add(value);
      } else if (_constants.containsKey(token)) {
        stack.add(_constants[token]!);
      } else if (token == '~') {
        if (stack.isEmpty)
          throw StateError(
            'Invalid expression: Unary operator missing operand.',
          );
        stack.add(-stack.removeLast());
      } else if (_isFunction(token)) {
        if (stack.isEmpty)
          throw StateError('Invalid expression: Function missing operand.');
        double operand = stack.removeLast();
        stack.add(_applyFunction(token, operand));
      } else {
        if (stack.length < 2)
          throw StateError(
            'Invalid expression: Binary operator missing operands.',
          );
        double op2 = stack.removeLast();
        double op1 = stack.removeLast();
        stack.add(_applyOperator(token, op1, op2));
      }
    }

    if (stack.length != 1) {
      throw StateError(
        'Invalid expression format or unhandled tokens remaining.',
      );
    }

    return stack.single;
  }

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
  print('--- Dart Advanced Expression Evaluator (Second Fix Attempt) ---');
  final evaluator = ExpressionEvaluator();

  // Expected Success Cases:
  _runEval(evaluator, "(5 + 2) * 3"); // Expected: 21.0
  _runEval(evaluator, "10 / (2 - 4) + 1"); // Expected: -4.0
  _runEval(evaluator, "cos(pi) + sqrt(4)"); // Expected: 1.0
  _runEval(evaluator, "ceil(sqrt(10))"); // Expected: 4.0

  // Previously Passed Cases:
  _runEval(evaluator, "5 + 2 * 3"); // Expected: 11.0
  _runEval(evaluator, "5 + -2 * 3"); // Expected: -1.0

  // Error cases
  _runEval(evaluator, "(5 + 2"); // Expected: Mismatched parenthesis error
  _runEval(evaluator, "10 / 0"); // Expected: Division by zero error
}

void _runEval(ExpressionEvaluator evaluator, String code) {
  try {
    final result = evaluator.evaluate(code);
    print('\n[Code] $code');
    print('[Result] $result');
  } catch (e) {
    print('\n[Code] $code');
    print('[Error] ${e.toString()}');
  }
}
