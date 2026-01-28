String? validateEmail(String? value) {
  const pattern =
      r"(?:[a-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'*+/=?^_`{|}~-]+)*|"
      r'"(?:[\x01-\x08\x0b\x0c\x0e-\x1f\x21\x23-\x5b\x5d-\x7f]|\\'
      r'[\x01-\x09\x0b\x0c\x0e-\x7f])*")@'
      r'(?:(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+'
      r'[a-z0-9](?:[a-z0-9-]*[a-z0-9])?|\['
      r'(?:(?:(2(5[0-5]|[0-4][0-9])|1[0-9][0-9]|[1-9]?[0-9]))\.){3}'
      r'(?:(2(5[0-5]|[0-4][0-9])|1[0-9][0-9]|[1-9]?[0-9])|'
      r'[a-z0-9-]*[a-z0-9]:'
      r'(?:[\x01-\x08\x0b\x0c\x0e-\x1f\x21-\x5a\x53-\x7f]|\\'
      r'[\x01-\x09\x0b\x0c\x0e-\x7f])+)\])';

  if (value == null || value.isEmpty) {
    return 'Please enter email';
  }

  if (value.length > 30) {
    return 'Email must not exceed 30 characters';
  }

  final regex = RegExp(pattern);

  if (!regex.hasMatch(value)) {
    return 'Enter a valid email address';
  }

  return null;
}


String? validatePassword(String? value) {
  RegExp regex =
      RegExp(r'^(?=.*?[A-Z])(?=.*?[a-z])(?=.*?[0-9])(?=.*?[!@#\$&*~]).{8,}$');

  if (value == null || value.isEmpty) {
    return 'Please enter password';
  } else if (!regex.hasMatch(value)) {
    return 'Password must contain:\n• 1 upper case\n• 1 lower case\n• 1 digit\n• 1 special character\n• Min 8 characters';
  } else {
    return null;
  }
}
