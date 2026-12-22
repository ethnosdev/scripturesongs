import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;

  const AboutScreen({super.key, this.embedded = false, this.onBack});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  bool _isCopied = false;

  void _copyEmail() {
    Clipboard.setData(const ClipboardData(text: 'contact@ethnos.dev'));
    setState(() => _isCopied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied contact@ethnos.dev')),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _isCopied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = EditorialColors.of(context);
    final baseStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(
      fontSize: 16,
      height: 1.65,
      color: colors.inkPrimary,
    );
    final linkStyle = baseStyle?.copyWith(
      color: colors.brandAccent,
      decoration: TextDecoration.underline,
      decorationColor: colors.brandAccent.withValues(alpha: 0.6),
      fontWeight: FontWeight.w600,
    );

    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            widget.embedded ? 32 : 22,
            widget.embedded ? 28 : 16,
            widget.embedded ? 32 : 22,
            64,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.embedded && widget.onBack != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextButton.icon(
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Settings'),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.inkSecondary,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              Text(
                'ABOUT THE PROJECT',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  letterSpacing: 1.5,
                  color: colors.brandAccent,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Scripture Songs',
                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  fontFamily: AppTheme.displayFont,
                ),
              ),
              const SizedBox(height: 6),
              FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, snapshot) => Text(
                  'Version ${snapshot.data?.version ?? '…'}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.inkTertiary,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 22),
                child: Divider(),
              ),
              Text(
                "This is a project to put the words of the entire Bible to music. We believe that God's word should be available without cost and without restriction. All of the songs in this app are free to listen to, free to download, free to share, and free to modify.",
                style: baseStyle,
              ),
              const SizedBox(height: 18),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'The lyrics are the plain text of the ',
                      style: baseStyle,
                    ),
                    TextSpan(
                      text: 'Berean Standard Bible',
                      style: linkStyle,
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => _launchBSBApp(context),
                    ),
                    TextSpan(
                      text:
                          ', a modern English translation from Hebrew and Greek that was released to the public domain in 2023.',
                      style: baseStyle,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'The music and voices were generated with Suno and ElevenLabs. Our goal is to create a select list of high quality songs that make it enjoyable to listen to scripture. We are not interested in mass producing AI slop.',
                style: baseStyle,
              ),
              const SizedBox(height: 18),
              Text(
                'If you would like to join this project and put one book or chapter of the Bible to music, please contact us.',
                style: baseStyle,
              ),
              const SizedBox(height: 36),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(Icons.mail_outline_rounded, color: colors.brandAccent),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Get in touch',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(color: colors.inkPrimary),
                            ),
                            Text(
                              'contact@ethnos.dev',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _copyEmail,
                        icon: Icon(
                          _isCopied ? Icons.check_rounded : Icons.copy_rounded,
                          size: 16,
                        ),
                        label: Text(_isCopied ? 'Copied' : 'Copy'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.embedded) return body;

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: body,
    );
  }

  Future<void> _launchBSBApp(BuildContext context) async {
    Uri url;
    if (Platform.isAndroid) {
      url = Uri.parse(
        'https://play.google.com/store/apps/details?id=dev.ethnos.bsb',
      );
    } else if (Platform.isIOS) {
      url = Uri.parse(
        'https://apps.apple.com/gb/app/berean-standard-bible/id6740620392',
      );
    } else {
      url = Uri.parse('https://berean.bible');
    }

    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the app store link.')),
        );
      }
    }
  }
}
