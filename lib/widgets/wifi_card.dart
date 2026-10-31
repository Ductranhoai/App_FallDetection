import 'package:flutter/material.dart';

import '../services/ble_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'ui_kit.dart';

class WifiCard extends StatefulWidget {
  const WifiCard({super.key, required this.ble});

  final BleService ble;

  @override
  State<WifiCard> createState() => _WifiCardState();
}

class _WifiCardState extends State<WifiCard> {
  late final TextEditingController _ssidController;
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _ssidController = TextEditingController(text: widget.ble.savedSsid ?? '');
  }

  @override
  void dispose() {
    _ssidController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final error = await widget.ble.provisionWifi(
      _ssidController.text,
      _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (error != null) {
      _showMessage(error);
      return;
    }
    _passwordController.clear();
    _showMessage('WiFi configuration sent to device');
  }

  Future<void> _clearWifi() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove saved WiFi?'),
        content: const Text(
          'The device will forget the current WiFi network and disconnect.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final error = await widget.ble.clearWifi();
    if (!mounted) return;
    if (error != null) {
      _showMessage(error);
      return;
    }
    _ssidController.clear();
    _showMessage('WiFi removal command sent');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  PillTone get _wifiTone {
    return switch (widget.ble.wifiState) {
      'connected' => PillTone.success,
      'failed' || 'error' => PillTone.danger,
      'configuring' || 'sending' || 'busy' => PillTone.warning,
      _ => PillTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ble = widget.ble;
    final enabled = ble.isReady && !_sending;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.wifi_rounded,
                    color: AppColors.cyan,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WiFi network',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Provision the device over BLE',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: wifiStateLabel(ble.wifiState),
                  tone: _wifiTone,
                  compact: true,
                ),
              ],
            ),
            if (ble.ipAddress != null && ble.ipAddress!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lan_outlined,
                      size: 16,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Device IP',
                      style: theme.textTheme.bodySmall,
                    ),
                    const Spacer(),
                    Text(
                      ble.ipAddress!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _ssidController,
              enabled: enabled,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'WiFi network name',
                hintText: 'Your 2.4 GHz network',
                prefixIcon: Icon(Icons.router_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              enabled: enabled,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'WiFi password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'ESP32-C3 supports 2.4 GHz WiFi only.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: enabled ? _submit : null,
                    icon: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 19),
                    label: Text(_sending ? 'Sending...' : 'Send configuration'),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: 'Remove saved WiFi',
                  onPressed: enabled ? _clearWifi : null,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            if (!ble.isReady) ...[
              const SizedBox(height: 12),
              Text(
                'Connect to the device over BLE to configure WiFi.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
