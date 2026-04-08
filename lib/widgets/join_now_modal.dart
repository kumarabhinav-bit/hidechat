import 'package:flutter/cupertino.dart';
import '../main.dart';
import '../screens/chat_screen.dart';

class JoinNowModal extends StatefulWidget {
  const JoinNowModal({super.key});

  @override
  State<JoinNowModal> createState() => _JoinNowModalState();
}

class _JoinNowModalState extends State<JoinNowModal> {
  final _tokenController = TextEditingController();
  bool _isLoading = false;

  Future<void> _handleJoin() async {
    final token = _tokenController.text.trim().toUpperCase();
    if (token.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final currentUser = supabase.auth.currentUser;
      if (currentUser == null) throw Exception('Not logged in');

      // 1. Find user by token
      final peerResp = await supabase
          .from('users')
          .select()
          .eq('token', token)
          .maybeSingle();

      if (peerResp == null) {
        throw Exception('Invalid token. Ask your friend to share their token from Settings.');
      }

      final peerId = peerResp['id'] as String;

      if (peerId == currentUser.id) {
        throw Exception('You cannot connect with yourself!');
      }

      // 2. Check if connection exists in EITHER direction using two separate queries
      final conn1 = await supabase
          .from('connections')
          .select()
          .eq('user1_id', currentUser.id)
          .eq('user2_id', peerId)
          .maybeSingle();

      final conn2 = conn1 == null
          ? await supabase
              .from('connections')
              .select()
              .eq('user1_id', peerId)
              .eq('user2_id', currentUser.id)
              .maybeSingle()
          : null;

      final existingConn = conn1 ?? conn2;
      String connectionId;

      if (existingConn != null) {
        connectionId = existingConn['id'] as String;
      } else {
        // 3. Create new connection
        final newConn = await supabase.from('connections').insert({
          'user1_id': currentUser.id,
          'user2_id': peerId,
        }).select().single();

        connectionId = newConn['id'] as String;
      }

      if (mounted) {
        Navigator.pop(context); // close modal
        Navigator.of(context, rootNavigator: true).push(
          CupertinoPageRoute(
            builder: (context) => ChatScreen(
              connectionId: connectionId,
              peerId: peerId,
              peerName: peerResp['username'] as String? ?? 'Anonymous',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showCupertinoDialog(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Error'),
            content: Text(e.toString()),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              )
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: CupertinoColors.systemBackground.resolveFrom(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: CupertinoColors.systemGrey,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Join via Token',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Enter the unique token of the person you want to connect with.',
                textAlign: TextAlign.center,
                style: TextStyle(color: CupertinoColors.systemGrey),
              ),
              const SizedBox(height: 24),
              CupertinoTextField(
                controller: _tokenController,
                placeholder: 'Enter Token (e.g. ABCDEF)',
                textCapitalization: TextCapitalization.characters,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: CupertinoColors.darkBackgroundGray,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 24),
              if (_isLoading)
                const CupertinoActivityIndicator()
              else
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton.filled(
                    onPressed: _handleJoin,
                    child: const Text('Connect & Chat'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
