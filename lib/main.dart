import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

final DynamicLibrary nativeLib = Platform.isAndroid ? DynamicLibrary.open('libnative_bridge.so') : DynamicLibrary.process();

// Updated typedef to accept TWO strings
typedef DecryptFuncC = Pointer<Utf8> Function(Pointer<Utf8> cipher, Pointer<Utf8> key);
typedef DecryptFuncDart = Pointer<Utf8> Function(Pointer<Utf8> cipher, Pointer<Utf8> key);

final DecryptFuncDart decryptPresentQr = nativeLib.lookup<NativeFunction<DecryptFuncC>>('decrypt_present_qr').asFunction();

void main() => runApp(const MaterialApp(home: PRESENT80App(), debugShowCheckedModeBanner: false));

class PRESENT80App extends StatefulWidget {
  const PRESENT80App({super.key});
  @override
  State<PRESENT80App> createState() => _PRESENT80AppState();
}

class _PRESENT80AppState extends State<PRESENT80App> {
  String capturedCipher = "";
  String resultText = "";
  bool isScanning = true;
  final TextEditingController keyController = TextEditingController(text: "0123456789ABCDEF0123"); // Default Key

  void runDecryption() {
    if (keyController.text.length != 20) {
      setState(() => resultText = "Error: Key must be 20 hex chars");
      return;
    }
    final cipherPtr = capturedCipher.toNativeUtf8();
    final keyPtr = keyController.text.toNativeUtf8();

    final plainPtr = decryptPresentQr(cipherPtr, keyPtr);

    setState(() {
      resultText = "Plaintext: ${plainPtr.toDartString()}";
    });

    calloc.free(cipherPtr);
    calloc.free(keyPtr);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("PRESENT-80 Decryptor"), backgroundColor: Colors.black87),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 1. Smaller, Styled Camera Window
            if (isScanning)
              Container(
                height: 250, // Fixed small height
                margin: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.blueAccent, width: 3),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: MobileScanner(
                    onDetect: (capture) {
                      final code = capture.barcodes.first.rawValue;
                      if (code != null && code.length == 16) {
                        setState(() {
                          capturedCipher = code;
                          isScanning = false;
                          resultText = "Ciphertext Captured!";
                        });
                      }
                    },
                  ),
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.only(top: 40, bottom: 20),
                child: Icon(Icons.lock_open_rounded, color: Colors.green, size: 80),
              ),

            // 2. Data & Input Area
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(
                children: [
                  // Show the captured Hex in a code-style box
                  if (capturedCipher.isNotEmpty) ...[
                    const Text("CAPTURED CIPHERTEXT", style: TextStyle(fontSize: 12, color: Colors.grey, letterSpacing: 1.5)),
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(8)),
                      child: Text(capturedCipher, style: const TextStyle(fontFamily: 'monospace', fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // Master Key Input
                  TextField(
                    controller: keyController,
                    style: const TextStyle(fontFamily: 'monospace'),
                    decoration: InputDecoration(
                      labelText: "80-bit Master Key (20 Hex)",
                      prefixIcon: const Icon(Icons.key),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),

                  const SizedBox(height: 25),

                  // Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: runDecryption,
                      child: const Text("DECRYPT DATA", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // The Big Reveal (Results)
                  if (resultText.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: Colors.blue.withOpacity(0.3)),
                      ),
                      child: Column(
                        children: [
                          const Text("DECRYPTED PLAINTEXT", style: TextStyle(fontSize: 12, color: Colors.blue)),
                          const SizedBox(height: 10),
                          SelectableText(
                            resultText.replaceAll("Plaintext: ", ""),
                            style: const TextStyle(fontSize: 22, fontFamily: 'monospace', fontWeight: FontWeight.bold, color: Colors.blue),
                          ),
                        ],
                      ),
                    ),

                  if (!isScanning)
                    TextButton.icon(
                      onPressed: () => setState(() { isScanning = true; resultText = ""; }),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text("Scan New QR"),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}