import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/localization/app_strings.dart';
import '../../../domain/entities/call_entity.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_state.dart';
import '../../blocs/calls/calls_bloc.dart';
import '../../blocs/calls/calls_event.dart';
import '../../blocs/calls/calls_state.dart';
import '../common/empty_state.dart';

/// Calls tab content - StatelessWidget, state in CallsBloc (SRP).
/// CallsBloc is provided by parent; parent dispatches CallsLoadRequested when tab is selected.
class CallsTabContent extends StatelessWidget {
  const CallsTabContent({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CallsBloc, CallsState>(
      builder: (context, state) {
        if (state.status == CallsStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == CallsStatus.error && state.errorMessage != null) {
          return _CallsErrorView(message: state.errorMessage!);
        }
        if (state.calls.isEmpty) {
          return const EmptyState(
            icon: Icons.phone_outlined,
            title: AppStrings.noCallsTitle,
            subtitle: AppStrings.noCallsSubtitle,
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            context.read<CallsBloc>().add(const CallsRefreshRequested());
          },
          child: BlocBuilder<AuthBloc, AuthState>(
            buildWhen: (prev, curr) => prev.user?.id != curr.user?.id,
            builder: (context, authState) {
              final currentUserId = authState.user?.id;
              return ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: state.calls.length,
                itemBuilder: (context, index) {
                  final call = state.calls[index];
                  return _CallListTile(
                    call: call,
                    currentUserId: currentUserId,
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _CallsErrorView extends StatelessWidget {
  final String message;

  const _CallsErrorView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.red[300]),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.red[300]),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => context.read<CallsBloc>().add(const CallsLoadRequested()),
            child: const Text('Повторить'),
          ),
        ],
      ),
    );
  }
}

class _CallListTile extends StatelessWidget {
  final CallEntity call;
  final String? currentUserId;

  const _CallListTile({
    required this.call,
    this.currentUserId,
  });

  bool get _isOutgoing => call.callerId == currentUserId;

  String get _subtitle {
    final missed = call.endReason == 'missed' || call.status == 'missed';
    if (missed) return _isOutgoing ? 'Missed' : 'Missed call';
    if (call.endReason == 'declined') return 'Declined';
    if (call.endReason == 'completed' && call.duration > 0) {
      final m = call.duration ~/ 60;
      final s = call.duration % 60;
      return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return _isOutgoing ? 'Outgoing' : 'Incoming';
  }

  String get _otherId => _isOutgoing ? call.calleeId : call.callerId;

  IconData get _icon => call.callType == 'audio' ? Icons.call : Icons.videocam;

  static String _formatTime(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    if (dt.year == now.year) {
      return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}';
    }
    return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isMissed = _subtitle.toLowerCase().contains('missed');
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Icon(
          _icon,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
      title: Text(
        _otherId.isNotEmpty ? 'Call ${_otherId.substring(0, _otherId.length > 8 ? 8 : _otherId.length)}...' : 'Unknown',
        style: TextStyle(
          fontWeight: isMissed ? FontWeight.w600 : FontWeight.normal,
          color: isMissed ? Colors.red[400] : null,
        ),
      ),
      subtitle: Text(_subtitle),
      trailing: Text(
        _formatTime(call.createdAt),
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
