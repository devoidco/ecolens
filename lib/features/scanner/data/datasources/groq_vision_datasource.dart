// lib/features/scanner/data/datasources/groq_vision_datasource.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:gryn/core/constants/api_constants.dart';

class GroqVisionDatasource {
  Future<Map<String, dynamic>> analyzeImage(Uint8List bytes) async {
    return compute(_analyzeInIsolate, bytes);
  }
}

Future<Map<String, dynamic>> _analyzeInIsolate(Uint8List bytes) async {
  final base64Image = base64Encode(bytes);

  final response = await http
      .post(
        Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
        headers: {
          'Authorization': 'Bearer $groqApiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': groqVisionModel,
          'messages': [
            {
              'role': 'system',
              'content': '''
You are a computer vision system.

Return ONLY valid raw JSON.
Do NOT use markdown.
Do NOT add explanations.

Format:
{
  "label": "string",
  "confidence": 0.0,
  "materials": [
    {
      "material": "string",
      "fraction": 0.0,
      "mass_grams": 0.0
    }
  ]
}
''',
            },
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': 'Analyze this product image.'},
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:image/jpeg;base64,$base64Image'},
                },
              ],
            },
          ],
          'temperature': 0.2,
          'max_tokens': 700,
        }),
      )
      .timeout(const Duration(seconds: 40));

  if (response.statusCode != 200) {
    throw Exception('Groq API Error: ${response.body}');
  }

  final decoded = jsonDecode(response.body);
  String content = decoded['choices'][0]['message']['content'];

  content = content
      .trim()
      .replaceAll('```json', '')
      .replaceAll('```', '')
      .replaceAll('\n', '');

  return jsonDecode(content);
}
