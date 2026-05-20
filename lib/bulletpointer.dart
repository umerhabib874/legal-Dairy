import 'package:flutter/services.dart';

class BulletPointFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {

    // If the text is empty, start with a bullet
    if (newValue.text.isEmpty) {
      return newValue.copyWith(
        text: '• ',
        selection: const TextSelection.collapsed(offset: 2),
      );
    }

    String newText = newValue.text;

    // If the user deletes everything except the bullet, let them delete it
    if (newText == '•' || newText == '• ') {
      return newValue;
    }

    // If the user presses "Enter" (starts a new line)
    if (newText.endsWith('\n')) {
      newText = '$newText• ';
      return newValue.copyWith(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
    }

    return newValue;
  }
}