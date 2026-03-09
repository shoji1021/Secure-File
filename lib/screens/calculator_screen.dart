import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../utils/app_theme.dart';
import '../providers/vault_provider.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen>
    with SingleTickerProviderStateMixin {
  String _display = '0';
  String _expression = '';
  double? _prevValue;
  String? _operator;
  bool _shouldReset = false;
  // 隠しパスワード入力バッファ（電卓の入力をパスワードとして解釈）
  String _hiddenInput = '';
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 8).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onButton(String label) {
    setState(() {
      _hiddenInput += label;

      if (label == 'AC' || label == 'C') {
        _clear();
        _hiddenInput = '';
        return;
      }

      if (label == '=') {
        // 隠し入力チェック: =が含まれた時点でパスワード判定
        _checkHiddenPassword(_hiddenInput);
        _calculate();
        return;
      }

      if (label == '+/-') {
        _toggleSign();
        return;
      }

      if (label == '%') {
        _percentage();
        return;
      }

      if (['+', '−', '×', '÷'].contains(label)) {
        _setOperator(label);
        return;
      }

      if (label == '.') {
        _addDecimal();
        return;
      }

      _addDigit(label);
    });
  }

  Future<void> _checkHiddenPassword(String input) async {
    // パスワード形式: 数字+演算子+数字+= 例: "1337="
    final provider = context.read<VaultProvider>();
    if (provider.isLocked) return;

    // 入力全体をパスワードとして検証
    // 例: "1337=" → 1337= がパスワード
    final success = await provider.unlock(input);
    if (!success && input.length > 3) {
      // 失敗アニメーション（UIには何も表示しない）
      _shakeController.forward(from: 0);
    }
    setState(() {
      _hiddenInput = '';
    });
  }

  void _clear() {
    _display = '0';
    _expression = '';
    _prevValue = null;
    _operator = null;
    _shouldReset = false;
  }

  void _addDigit(String digit) {
    if (_shouldReset) {
      _display = digit;
      _shouldReset = false;
    } else {
      if (_display == '0') {
        _display = digit;
      } else if (_display.length < 12) {
        _display += digit;
      }
    }
  }

  void _addDecimal() {
    if (_shouldReset) {
      _display = '0.';
      _shouldReset = false;
      return;
    }
    if (!_display.contains('.')) {
      _display += '.';
    }
  }

  void _toggleSign() {
    if (_display != '0') {
      if (_display.startsWith('-')) {
        _display = _display.substring(1);
      } else {
        _display = '-$_display';
      }
    }
  }

  void _percentage() {
    final value = double.tryParse(_display) ?? 0;
    _display = _formatNumber(value / 100);
  }

  void _setOperator(String op) {
    _prevValue = double.tryParse(_display) ?? 0;
    _operator = op;
    _expression = '$_display $op';
    _shouldReset = true;
  }

  void _calculate() {
    if (_operator == null || _prevValue == null) {
      _shouldReset = true;
      return;
    }
    final current = double.tryParse(_display) ?? 0;
    double result = 0;
    switch (_operator) {
      case '+':
        result = _prevValue! + current;
        break;
      case '−':
        result = _prevValue! - current;
        break;
      case '×':
        result = _prevValue! * current;
        break;
      case '÷':
        result = current != 0 ? _prevValue! / current : 0;
        break;
    }
    _expression = '';
    _display = _formatNumber(result);
    _prevValue = null;
    _operator = null;
    _shouldReset = true;
  }

  String _formatNumber(double value) {
    if (value == value.truncateToDouble() && value.abs() < 1e12) {
      return value.toInt().toString();
    }
    return value.toStringAsPrecision(10)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          backgroundColor: AppTheme.black,
          body: SafeArea(
            child: AnimatedBuilder(
              animation: _shakeAnimation,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(
                    _shakeController.isAnimating
                        ? (_shakeAnimation.value *
                            ((_shakeController.value * 10).toInt() % 2 == 0
                                ? 1
                                : -1))
                        : 0,
                    0,
                  ),
                  child: child,
                );
              },
              child: Column(
                children: [
                  // Display
                  Expanded(
                    flex: 3,
                    child: _buildDisplay(),
                  ),
                  // Keypad
                  Expanded(
                    flex: 5,
                    child: _buildKeypad(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDisplay() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Expression (小さく)
          if (_expression.isNotEmpty)
            Text(
              _expression,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 20,
                fontWeight: FontWeight.w300,
              ),
              textAlign: TextAlign.right,
            ),
          const SizedBox(height: 8),
          // Main display
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              _display,
              style: const TextStyle(
                color: AppTheme.white,
                fontSize: 72,
                fontWeight: FontWeight.w200,
                letterSpacing: -2,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeypad() {
    final buttons = [
      ['AC', '+/-', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '−'],
      ['1', '2', '3', '+'],
      ['0', '.', '='],
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        children: buttons.map((row) {
          return Expanded(
            child: Row(
              children: row.map((label) {
                final isWide = label == '0';
                return Expanded(
                  flex: isWide ? 2 : 1,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: _CalcButton(
                      label: label,
                      onTap: () => _onButton(label),
                      type: _getButtonType(label),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }

  ButtonType _getButtonType(String label) {
    if (['AC', '+/-', '%'].contains(label)) return ButtonType.function;
    if (['÷', '×', '−', '+', '='].contains(label)) return ButtonType.operator;
    return ButtonType.number;
  }
}

enum ButtonType { number, operator, function }

class _CalcButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final ButtonType type;

  const _CalcButton({
    required this.label,
    required this.onTap,
    required this.type,
  });

  @override
  State<_CalcButton> createState() => _CalcButtonState();
}

class _CalcButtonState extends State<_CalcButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.92).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color get _bgColor {
    switch (widget.type) {
      case ButtonType.function:
        return AppTheme.lightGrey;
      case ButtonType.operator:
        return widget.label == '='
            ? AppTheme.orange
            : AppTheme.orangeDark.withValues(alpha: 0.85);
      case ButtonType.number:
        return AppTheme.mediumGrey;
    }
  }

  Color get _textColor {
    switch (widget.type) {
      case ButtonType.function:
        return AppTheme.white;
      case ButtonType.operator:
        return AppTheme.white;
      case ButtonType.number:
        return AppTheme.white;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Container(
          decoration: BoxDecoration(
            color: _bgColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              widget.label,
              style: TextStyle(
                color: _textColor,
                fontSize: widget.label.length > 1 ? 20 : 28,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
