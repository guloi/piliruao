/// 互动视频的 condition / native_action 表达式求值。
///
/// B 站只使用 `$变量`、数字、括号和 `+ - * / >= <= == != > < && ||`
/// 这一小组语法，这里不借助 eval，避免注入并保证异常情况下仍可交互。

bool evalSteinCondition(String? expression, Map<String, double> vars) {
  final source = expression?.trim() ?? '';
  if (source.isEmpty) return true;
  try {
    return _evalExpression(source, vars) != 0;
  } catch (_) {
    // 解析失败时宁可多显示一个选项，也不能把用户锁死。
    return true;
  }
}

Map<String, double> applySteinAction(
  String? action,
  Map<String, double> vars,
) {
  final out = <String, double>{...vars};
  for (final statement in (action ?? '').split(';')) {
    final tokens = _tokenize(statement);
    if (tokens.isEmpty || tokens.first.type != _TokenType.variable) continue;

    String op;
    int rhsStart;
    if (tokens.length > 1 &&
        tokens[1].type == _TokenType.operator &&
        tokens[1].text == '=') {
      op = '=';
      rhsStart = 2;
    } else if (tokens.length > 2 &&
        tokens[1].type == _TokenType.operator &&
        const {'+', '-', '*', '/'}.contains(tokens[1].text) &&
        tokens[2].type == _TokenType.operator &&
        tokens[2].text == '=') {
      op = '${tokens[1].text}=';
      rhsStart = 3;
    } else {
      continue;
    }
    if (rhsStart >= tokens.length) continue;

    final rhs = tokens.sublist(rhsStart);
    final parser = _Parser(rhs, out);
    final double value;
    try {
      value = parser.parseOr();
      if (!parser.atEnd || !value.isFinite) continue;
    } catch (_) {
      continue;
    }

    final key = tokens.first.text;
    final current = out[key] ?? 0;
    switch (op) {
      case '=':
        out[key] = value;
      case '+=':
        out[key] = current + value;
      case '-=':
        out[key] = current - value;
      case '*=':
        out[key] = current * value;
      case '/=':
        out[key] = value == 0 ? 0 : current / value;
    }
  }
  return out;
}

double _evalExpression(String source, Map<String, double> vars) {
  final tokens = _tokenize(source);
  if (tokens.isEmpty || tokens.any((e) => e.type == _TokenType.bad)) {
    throw const FormatException('invalid expression');
  }
  final parser = _Parser(tokens, vars);
  final value = parser.parseOr();
  if (!parser.atEnd || !value.isFinite) {
    throw const FormatException('trailing expression');
  }
  return value;
}

enum _TokenType { variable, number, operator, bad }

class _Token {
  const _Token(this.type, this.text, [this.number = 0]);
  final _TokenType type;
  final String text;
  final double number;
}

List<_Token> _tokenize(String source) {
  final tokens = <_Token>[];
  var i = 0;
  while (i < source.length) {
    final ch = source[i];
    if (ch.trim().isEmpty) {
      i++;
      continue;
    }
    if (ch == r'$') {
      var end = i + 1;
      while (end < source.length && _isVarChar(source[end])) {
        end++;
      }
      if (end == i + 1) {
        tokens.add(const _Token(_TokenType.bad, r'$'));
        i++;
        continue;
      }
      tokens.add(
        _Token(_TokenType.variable, source.substring(i, end)),
      );
      i = end;
      continue;
    }
    if (_isDigit(ch) || ch == '.') {
      var end = i + 1;
      while (end < source.length &&
          (_isDigit(source[end]) || source[end] == '.')) {
        end++;
      }
      final number = double.tryParse(source.substring(i, end));
      tokens.add(
        number == null
            ? _Token(_TokenType.bad, source.substring(i, end))
            : _Token(_TokenType.number, source.substring(i, end), number),
      );
      i = end;
      continue;
    }
    if (i + 1 < source.length) {
      final two = source.substring(i, i + 2);
      if (const {
        '>=',
        '<=',
        '==',
        '!=',
        '&&',
        '||',
      }.contains(two)) {
        tokens.add(_Token(_TokenType.operator, two));
        i += 2;
        continue;
      }
    }
    if ('+-*/><=()'.contains(ch)) {
      tokens.add(_Token(_TokenType.operator, ch));
      i++;
      continue;
    }
    tokens.add(_Token(_TokenType.bad, ch));
    i++;
  }
  return tokens;
}

bool _isDigit(String ch) => ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;

bool _isVarChar(String ch) {
  final code = ch.codeUnitAt(0);
  return (code >= 48 && code <= 57) ||
      (code >= 65 && code <= 90) ||
      (code >= 97 && code <= 122) ||
      code == 95;
}

class _Parser {
  _Parser(this.tokens, this.vars);

  final List<_Token> tokens;
  final Map<String, double> vars;
  int index = 0;

  bool get atEnd => index >= tokens.length;

  _Token? get peek => index < tokens.length ? tokens[index] : null;

  bool eat(String value) {
    final token = peek;
    if (token != null &&
        token.type == _TokenType.operator &&
        token.text == value) {
      index++;
      return true;
    }
    return false;
  }

  double parseOr() {
    var value = parseAnd();
    while (eat('||')) {
      final right = parseAnd();
      value = value != 0 || right != 0 ? 1.0 : 0.0;
    }
    return value;
  }

  double parseAnd() {
    var value = parseComparison();
    while (eat('&&')) {
      final right = parseComparison();
      value = value != 0 && right != 0 ? 1.0 : 0.0;
    }
    return value;
  }

  double parseComparison() {
    var value = parseAdd();
    final token = peek;
    if (token != null &&
        token.type == _TokenType.operator &&
        const {'>=', '<=', '==', '!=', '>', '<'}.contains(token.text)) {
      index++;
      final right = parseAdd();
      value = switch (token.text) {
        '>=' => value >= right ? 1.0 : 0.0,
        '<=' => value <= right ? 1.0 : 0.0,
        '==' => value == right ? 1.0 : 0.0,
        '!=' => value != right ? 1.0 : 0.0,
        '>' => value > right ? 1.0 : 0.0,
        _ => value < right ? 1.0 : 0.0,
      };
    }
    return value;
  }

  double parseAdd() {
    var value = parseMul();
    while (true) {
      if (eat('+')) {
        value += parseMul();
      } else if (eat('-')) {
        value -= parseMul();
      } else {
        return value;
      }
    }
  }

  double parseMul() {
    var value = parseUnary();
    while (true) {
      if (eat('*')) {
        value *= parseUnary();
      } else if (eat('/')) {
        final right = parseUnary();
        value = right == 0 ? 0.0 : value / right;
      } else {
        return value;
      }
    }
  }

  double parseUnary() {
    if (eat('-')) return -parseUnary();
    if (eat('+')) return parseUnary();
    return parsePrimary();
  }

  double parsePrimary() {
    final token = peek;
    if (token == null) {
      throw const FormatException('unexpected end of expression');
    }
    if (eat('(')) {
      final value = parseOr();
      if (!eat(')')) {
        throw const FormatException('unclosed parenthesis');
      }
      return value;
    }
    index++;
    if (token.type == _TokenType.number) return token.number;
    if (token.type == _TokenType.variable) return vars[token.text] ?? 0;
    throw const FormatException('invalid token');
  }
}
