import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:proxy_server/providers/proxy_provider.dart';

class StatusCard extends StatelessWidget {
  final AppProxyProvider provider;

  const StatusCard({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final isRunning = provider.isRunning;
    final primaryColor = isRunning
        ? const Color(0xFF10B981)
        : const Color(0xFF6366F1); // Green or Indigo

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(0.15),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.grey[400],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isRunning
                              ? const Color(0xFF10B981)
                              : Colors.redAccent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            if (isRunning) ...[
                              BoxShadow(
                                color: const Color(0xFF10B981).withOpacity(0.4),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isRunning ? 'Active & Tunneling' : 'Disconnected',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isRunning
                              ? const Color(0xFF10B981)
                              : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Icon(
                isRunning ? Icons.wifi_tethering : Icons.wifi_tethering_off,
                size: 32,
                color: isRunning ? const Color(0xFF10B981) : Colors.grey[600],
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(color: Colors.white10),
          ),

          _buildInfoRow(
            context,
            icon: Icons.computer,
            label: 'Local IP / USB Tethering',
            value: provider.localIp,
            highlight: isRunning,
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            context,
            icon: Icons.settings_ethernet,
            label: 'Proxy Port',
            value: provider.port.toString(),
            highlight: isRunning,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required bool highlight,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: Colors.grey[400]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.inter(fontSize: 14, color: Colors.grey[400]),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.firaCode(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: highlight ? Colors.white : Colors.grey[300],
          ),
        ),
      ],
    );
  }
}
