import 'dart:io';

import 'package:fitness_trainer/cli/ft_cli_runner.dart';

Future<void> main(List<String> args) async {
  exitCode = await FtCliRunner.run(args);
}
