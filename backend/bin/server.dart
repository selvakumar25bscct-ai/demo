import 'dart:io';

import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:sqlite3/sqlite3.dart';
import 'package:strayspark_auth_server/auth_server.dart';
import 'package:strayspark_auth_server/smtp_password_reset_mailer.dart';

Future<void> main() async {
  final environment = Platform.environment;
  final host = environment['AUTH_HOST']?.trim().isNotEmpty == true
      ? environment['AUTH_HOST']!.trim()
      : '127.0.0.1';
  final port = int.tryParse(environment['AUTH_PORT'] ?? '8080');
  if (port == null || port < 1 || port > 65535) {
    throw StateError('AUTH_PORT must be a valid TCP port.');
  }
  final databasePath = environment['AUTH_DB_PATH']?.trim().isNotEmpty == true
      ? environment['AUTH_DB_PATH']!.trim()
      : 'data/strayspark-auth.db';
  final mailer = SmtpPasswordResetMailer.fromEnvironment();
  await File(databasePath).parent.create(recursive: true);

  final database = sqlite3.open(databasePath);
  final authServer = AuthServer(
    database: database,
    passwordResetMailer: mailer,
  );
  final server = await shelf_io.serve(authServer.handler, host, port);
  stdout.writeln(
    'StraySpark authentication server listening on '
    '${server.address.address}:${server.port}',
  );

  await ProcessSignal.sigint.watch().first;
  await server.close(force: true);
  database.close();
}
