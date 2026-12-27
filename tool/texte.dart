import 'dart:convert';
import 'dart:io';
import 'package:strichfit/texte.dart';

void main() => stdout.write(jsonEncode({for (var i = 0; i < sprachen.length; i++) sprachen[i]: gesprochen(i)}));
