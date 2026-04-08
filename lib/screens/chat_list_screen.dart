import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show CircleAvatar, Divider;
import '../main.dart';
import 'chat_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _currentUser = supabase.auth.currentUser;

  Stream<List<Map<String, dynamic>>> _getChatsStream() {
    if (_currentUser == null) return const Stream.empty();

    return supabase
        .from('connections')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((events) => events.where((item) => 
            item['user1_id'] == _currentUser.id || 
            item['user2_id'] == _currentUser.id).toList())
        .asyncMap((event) async {
          // Resolve users for these connections
          List<Map<String, dynamic>> enriched = [];
          for (var item in event) {
            String peerId = item['user1_id'] == _currentUser.id 
                ? item['user2_id'] 
                : item['user1_id'];

            final userResp = await supabase
                .from('users')
                .select()
                .eq('id', peerId)
                .maybeSingle();

            String name = userResp?['username'] ?? 'Unknown User';

            enriched.add({
              'connectionId': item['id'],
              'peerId': peerId,
              'peerName': name,
            });
          }
          return enriched;
        });
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Chats'),
      ),
      child: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _getChatsStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CupertinoActivityIndicator());
            }

            final chats = snapshot.data;

            if (chats == null || chats.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Text(
                    'No chats yet. Use "Join Now" to start a secure conversation.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: CupertinoColors.systemGrey),
                  ),
                ),
              );
            }

            return CustomScrollView(
              slivers: [
                SliverSafeArea(
                  top: false,
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final chat = chats[index];
                        return Column(
                          children: [
                            CupertinoListTile(
                              leadingSize: 50,
                              leading: const CircleAvatar(
                                backgroundColor: CupertinoColors.systemBlue,
                                child: Icon(CupertinoIcons.person_fill, color: CupertinoColors.white),
                              ),
                              title: Text(chat['peerName']),
                              subtitle: const Text('Tap to chat'), // could load latest message here
                              trailing: const Icon(CupertinoIcons.chevron_forward, color: CupertinoColors.systemGrey),
                              onTap: () {
                                Navigator.of(context).push(CupertinoPageRoute(
                                  builder: (context) => ChatScreen(
                                    connectionId: chat['connectionId'],
                                    peerId: chat['peerId'],
                                    peerName: chat['peerName'],
                                  ),
                                ));
                              },
                            ),
                            const Padding(
                              padding: EdgeInsets.only(left: 64.0),
                              child: Divider(
                                height: 1,
                                color: CupertinoColors.darkBackgroundGray,
                              ),
                            ),
                          ],
                        );
                      },
                      childCount: chats.length,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
