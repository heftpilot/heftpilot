import 'dart:io';

import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

/// The page was left to enter address, user and password by hand.
class QrVonHand {
  const QrVonHand();
}

/// Scans the QR code of the parents' account ("App verbinden"). Pops with
/// the [VerbindenCode] read, or with [QrVonHand]; the camera picture is
/// neither saved nor sent.
class QrScanSeite extends StatefulWidget {
  const QrScanSeite({super.key});

  @override
  State<QrScanSeite> createState() => _QrScanSeiteState();
}

class _QrScanSeiteState extends State<QrScanSeite> {
  final controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool fertig = false;
  String? hinweis;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void erkannt(BarcodeCapture aufnahme) {
    if (fertig) return;
    for (final b in aufnahme.barcodes) {
      final text = b.rawValue;
      if (text == null) continue;
      final code = verbindenAusQr(text);
      if (code != null) {
        fertig = true;
        Navigator.of(context).pop(code);
        return;
      }
      setState(() => hinweis = "Das ist kein Heftpilot-Code.");
    }
  }

  Widget kameraFehler(BuildContext context, MobileScannerException fehler) {
    final verweigert = fehler.errorCode == MobileScannerErrorCode.permissionDenied;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography, size: 48),
            const SizedBox(height: 12),
            Text(
              verweigert
                  ? "Ohne Zugriff auf die Kamera lässt sich der Code nicht lesen. "
                      "Du kannst ihn in den Einstellungen des Geräts erlauben – "
                      "oder Adresse, Benutzer und Passwort von Hand eingeben."
                  : "Die Kamera lässt sich nicht starten. Adresse, Benutzer "
                      "und Passwort kannst du auch von Hand eingeben.",
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            // iOS: the settings of the app are one tap away (Apple's advice);
            // Android has no link that works on every device
            if (verweigert && Platform.isIOS)
              FilledButton.icon(
                key: const ValueKey('einstellungen-oeffnen'),
                onPressed: () => launchUrl(Uri.parse('app-settings:')),
                icon: const Icon(Icons.settings),
                label: const Text('Einstellungen öffnen'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("QR-Code scannen")),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: erkannt,
            errorBuilder: kameraFehler,
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      hinweis ??
                          "Halte die Kamera auf den QR-Code im Konto auf "
                              "heftpilot.de („App verbinden“).",
                      textAlign: TextAlign.center,
                      style: hinweis == null
                          ? null
                          : const TextStyle(
                              color: Colors.red, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    // always there: no camera needed to connect
                    OutlinedButton.icon(
                      key: const ValueKey('von-hand'),
                      onPressed: () =>
                          Navigator.of(context).pop(const QrVonHand()),
                      icon: const Icon(Icons.edit),
                      label: const Text('Von Hand eingeben'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
