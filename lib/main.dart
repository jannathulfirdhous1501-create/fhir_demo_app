import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FHIR Demo App',
      theme: ThemeData(primarySwatch: Colors.teal),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String result = "No data yet";
  final String baseUrl = "http://127.0.0.1:8000"; // Change for mobile
  final TextEditingController termController = TextEditingController();
  final TextEditingController codeController = TextEditingController();

  // Dynamic GET/POST API call
  Future<void> callApi(String endpoint,
      {String method = "GET", Map<String, String>? body}) async {
    try {
      http.Response response;
      if (method == "POST") {
        response =
            await http.post(Uri.parse("$baseUrl/$endpoint"), body: body);
      } else {
        response = await http.get(Uri.parse("$baseUrl/$endpoint"));
      }

      if (response.statusCode == 200) {
        setState(() {
          result = jsonEncode(jsonDecode(response.body));
        });
      } else {
        setState(() {
          result = "Error: ${response.statusCode} - ${response.body}";
        });
      }
    } catch (e) {
      setState(() {
        result = "Failed: $e";
      });
    }
  }

  // Upload file (CSV or Bundle)
  Future<void> uploadFile(String endpoint) async {
    FilePickerResult? picked = await FilePicker.platform.pickFiles();
    if (picked != null) {
      File file = File(picked.files.single.path!);
      var request = http.MultipartRequest("POST", Uri.parse("$baseUrl/$endpoint"));
      request.files.add(await http.MultipartFile.fromPath("file", file.path));
      try {
        var response = await request.send();
        var respStr = await response.stream.bytesToString();
        setState(() {
          result = response.statusCode == 200 ? respStr : "Upload failed: $respStr";
        });
      } catch (e) {
        setState(() {
          result = "Upload failed: $e";
        });
      }
    }
  }

  // Dual Code Lookup
  Future<void> dualCodeLookup(String term) async {
    setState(() {
      result = "Loading dual code...";
    });

    try {
      final namasteResp = await http.get(Uri.parse(
          "$baseUrl/codes/search?term=$term&system=http://terminology.example.org/CodeSystem/namaste"));
      final icdResp = await http.post(Uri.parse("$baseUrl/icd11/fetch"));

      Map<String, dynamic> namasteData =
          namasteResp.statusCode == 200 ? jsonDecode(namasteResp.body) : {"error": "NAMASTE failed"};
      Map<String, dynamic> icdData =
          icdResp.statusCode == 200 ? jsonDecode(icdResp.body) : {"error": "ICD11 failed"};

      setState(() {
        result = jsonEncode({
          "NAMASTE": namasteData,
          "ICD11": icdData,
        });
      });
    } catch (e) {
      setState(() {
        result = "Dual code lookup failed: $e";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("FHIR Demo App")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: termController,
              decoration: const InputDecoration(
                  labelText: "Enter search term / dual code term"),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: codeController,
              decoration: const InputDecoration(labelText: "Enter code to translate"),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton(
                  onPressed: () => callApi(
                      "codes/search?term=${termController.text}&system=http://terminology.example.org/CodeSystem/namaste"),
                  child: const Text("Search Codes (NAMASTE)"),
                ),
                ElevatedButton(
                  onPressed: () => uploadFile("namaste/upload"),
                  child: const Text("Upload NAMASTE"),
                ),
                ElevatedButton(
                  onPressed: () => callApi("icd11/fetch", method: "POST"),
                  child: const Text("Fetch ICD-11"),
                ),
                ElevatedButton(
                  onPressed: () => dualCodeLookup(termController.text),
                  child: const Text("Dual Code Lookup"),
                ),
                ElevatedButton(
                  onPressed: () =>
                      callApi("translate?code=${codeController.text}"),
                  child: const Text("Translate Code"),
                ),
                ElevatedButton(
                  onPressed: () => uploadFile("bundle/upload"),
                  child: const Text("Upload Bundle"),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                child: Text(result, style: const TextStyle(fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
