import 'package:flutter/material.dart';

class ResultPage extends StatelessWidget {
  final Object? args;
  const ResultPage({super.key, this.args});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Result')),
      body: Center(child: Text('Result: ${args ?? 'no args'}')),
    );
  }
}
