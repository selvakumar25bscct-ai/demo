import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:strayspark_auth_server/auth_server.dart';

final class _UnusedMailer implements PasswordResetMailer {
  @override
  Future<void> sendCode(String email, String code) {
    throw StateError(
      'Email delivery is not used by administrator provisioning.',
    );
  }
}

Future<void> main() async {
  stdout.write('Administrator full name: ');
  final fullName = stdin.readLineSync();
  stdout.write('Administrator email: ');
  final email = stdin.readLineSync();
  stdout.write('Administrator phone: ');
  final phoneNumber = stdin.readLineSync();
  stdout.write('Administrator password: ');
  final echoMode = stdin.echoMode;
  String? password;
  try {
    stdin.echoMode = false;
    password = stdin.readLineSync();
  } finally {
    stdin.echoMode = echoMode;
  }
  stdout.writeln();

  if (fullName == null ||
      email == null ||
      phoneNumber == null ||
      password == null) {
    throw const FormatException('Administrator details are required.');
  }

  final databasePath =
      Platform.environment['AUTH_DB_PATH']?.trim().isNotEmpty == true
      ? Platform.environment['AUTH_DB_PATH']!.trim()
      : 'data/strayspark-auth.db';
  await File(databasePath).parent.create(recursive: true);
  final database = sqlite3.open(databasePath);
  try {
    final authServer = AuthServer(
      database: database,
      passwordResetMailer: _UnusedMailer(),
    );
    final id = await authServer.provisionAdministrator(
      fullName: fullName,
      email: email,
      phoneNumber: phoneNumber,
      password: password,
    );
    stdout.writeln('Administrator account created with ID $id.');
  } on AuthServerException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } finally {
    database.close();
  }
}
