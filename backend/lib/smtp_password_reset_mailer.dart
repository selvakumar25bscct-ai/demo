import 'dart:io';

import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

import 'auth_server.dart';

final class SmtpPasswordResetMailer implements PasswordResetMailer {
  SmtpPasswordResetMailer({
    required this.host,
    required this.port,
    required this.username,
    required this.password,
    required this.fromAddress,
  });

  final String host;
  final int port;
  final String username;
  final String password;
  final String fromAddress;

  static SmtpPasswordResetMailer? fromEnvironment({
    Map<String, String>? environment,
  }) {
    final settings = environment ?? Platform.environment;
    const keys = [
      'SMTP_HOST',
      'SMTP_PORT',
      'SMTP_USERNAME',
      'SMTP_PASSWORD',
      'SMTP_FROM',
    ];
    if (keys.every((key) => settings[key]?.trim().isEmpty ?? true)) {
      return null;
    }

    String required(String key) {
      final value = settings[key]?.trim();
      if (value == null || value.isEmpty) {
        throw StateError(
          'Required environment variable $key is not configured.',
        );
      }
      return value;
    }

    final port = int.tryParse(settings['SMTP_PORT'] ?? '587');
    if (port == null || port < 1 || port > 65535) {
      throw StateError('SMTP_PORT must be a valid TCP port.');
    }
    return SmtpPasswordResetMailer(
      host: required('SMTP_HOST'),
      port: port,
      username: required('SMTP_USERNAME'),
      password: required('SMTP_PASSWORD'),
      fromAddress: required('SMTP_FROM'),
    );
  }

  @override
  Future<void> sendCode(String email, String code) async {
    final message = Message()
      ..from = fromAddress
      ..recipients = [email]
      ..subject = 'StraySpark password recovery code'
      ..text =
          'Use this one-time code to reset your StraySpark password:\n\n'
          '$code\n\n'
          'The code expires in 30 minutes. If you did not request this, '
          'you can ignore this email.';
    try {
      await send(
        message,
        SmtpServer(
          host,
          port: port,
          username: username,
          password: password,
          ssl: port == 465,
          allowInsecure: false,
        ),
      );
    } on Exception {
      throw const MailDeliveryException();
    }
  }
}
