import 'package:strayspark_auth_server/smtp_password_reset_mailer.dart';
import 'package:test/test.dart';

void main() {
  test('SMTP is optional when no setting is provided', () {
    expect(
      SmtpPasswordResetMailer.fromEnvironment(environment: const {}),
      isNull,
    );
  });

  test('partial SMTP configuration fails clearly', () {
    expect(
      () => SmtpPasswordResetMailer.fromEnvironment(
        environment: const {'SMTP_PORT': '587'},
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('SMTP_HOST'),
        ),
      ),
    );
  });

  test('complete SMTP configuration is accepted', () {
    final mailer = SmtpPasswordResetMailer.fromEnvironment(
      environment: const {
        'SMTP_HOST': 'smtp.example.org',
        'SMTP_USERNAME': 'strayspark',
        'SMTP_PASSWORD': 'local-secret',
        'SMTP_FROM': 'no-reply@example.org',
      },
    );

    expect(mailer?.host, 'smtp.example.org');
    expect(mailer?.port, 587);
    expect(mailer?.fromAddress, 'no-reply@example.org');
  });

  test('invalid SMTP port is rejected', () {
    expect(
      () => SmtpPasswordResetMailer.fromEnvironment(
        environment: const {
          'SMTP_HOST': 'smtp.example.org',
          'SMTP_USERNAME': 'strayspark',
          'SMTP_PASSWORD': 'local-secret',
          'SMTP_FROM': 'no-reply@example.org',
          'SMTP_PORT': '99999',
        },
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('SMTP_PORT'),
        ),
      ),
    );
  });
}
