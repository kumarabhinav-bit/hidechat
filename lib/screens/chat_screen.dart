import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions, RealtimeChannel, RealtimeSubscribeStatus;
import 'package:dio/dio.dart';
import 'package:gal/gal.dart';
import '../main.dart';

class ChatScreen extends StatefulWidget {
  final String connectionId;
  final String peerId;
  final String peerName;

  const ChatScreen({
    super.key,
    required this.connectionId,
    required this.peerId,
    required this.peerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _currentUser = supabase.auth.currentUser;

  bool _peerIsTyping = false;
  bool _isUploading = false;
  bool _channelReady = false;
  Timer? _typingTimer;
  Timer? _stopTypingTimer;
  RealtimeChannel? _typingChannel;

  @override
  void initState() {
    super.initState();
    _subscribeTyping();
    _textController.addListener(_onTextChanged);
  }

  void _subscribeTyping() {
    final channelName = 'typing:${widget.connectionId}';
    _typingChannel = supabase.channel(channelName);
    _typingChannel!
        .onBroadcast(
          event: 'typing',
          callback: (payload) {
            final senderId = payload['userId'] as String?;
            if (senderId != null && senderId != _currentUser?.id) {
              // Peer is typing — show indicator and auto hide after 2s
              if (mounted) setState(() => _peerIsTyping = true);
              _typingTimer?.cancel();
              _typingTimer = Timer(const Duration(seconds: 2), () {
                if (mounted) setState(() => _peerIsTyping = false);
              });
            }
          },
        )
        .subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            _channelReady = true;
          }
        });
  }

  void _onTextChanged() {
    if (!_channelReady) return; // don't send until channel is ready
    // Debounce: cancel any pending and schedule a new send
    _stopTypingTimer?.cancel();
    _stopTypingTimer = Timer(const Duration(milliseconds: 300), () {
      _typingChannel?.sendBroadcastMessage(
        event: 'typing',
        payload: {'userId': _currentUser?.id ?? ''},
      );
    });
  }

  Stream<List<Map<String, dynamic>>> _getMessagesStream() {
    return supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: true)
        .map((events) => events
            .where((msg) =>
                (msg['sender_id'] == _currentUser!.id &&
                    msg['receiver_id'] == widget.peerId) ||
                (msg['sender_id'] == widget.peerId &&
                    msg['receiver_id'] == _currentUser.id))
            .toList());
  }

  Future<void> _sendMessage({String? message, String? imageUrl}) async {
    if (message == null && imageUrl == null) return;
    if (message != null && message.trim().isEmpty && imageUrl == null) return;

    try {
      await supabase.from('messages').insert({
        'sender_id': _currentUser!.id,
        'receiver_id': widget.peerId,
        'message': message?.trim(),
        'image_url': imageUrl,
      });
      _textController.clear();
      _scrollToBottom();
    } catch (e) {
      if (mounted) _showError('Send failed: $e');
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 85,
    );
    if (pickedFile == null) return;

    setState(() => _isUploading = true);

    try {
      final file = File(pickedFile.path);
      // Use userId subfolder to avoid name collisions and permission issues
      final fileName =
          '${_currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}.jpg';

      await supabase.storage.from('images').upload(
            fileName,
            file,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );

      final imageUrl =
          supabase.storage.from('images').getPublicUrl(fileName);
      await _sendMessage(imageUrl: imageUrl);
    } catch (e) {
      if (mounted) _showError('Image upload failed: $e');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 200,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _saveImage(String url) async {
    try {
      final response = await Dio().get(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      await Gal.putImageBytes(
        Uint8List.fromList(response.data),
        name: "HideChat_${DateTime.now().millisecondsSinceEpoch}",
      );
      if (mounted) {
        showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('Saved!'),
            content: const Text('Image saved to gallery.'),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              )
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) _showError('Failed to save image: $e');
    }
  }

  void _showImageOptions(String imageUrl) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Image Options'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              _saveImage(imageUrl);
            },
            child: const Text('Save to Gallery'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  void _showError(String message) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          )
        ],
      ),
    );
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    _typingTimer?.cancel();
    _stopTypingTimer?.cancel();
    _typingChannel?.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        previousPageTitle: 'Back',
        middle: Text(widget.peerName),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _getMessagesStream(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CupertinoActivityIndicator());
                  }

                  final messages = snapshot.data!;

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _scrollToBottom();
                  });

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    itemCount: messages.length + (_peerIsTyping ? 1 : 0),
                    itemBuilder: (context, index) {
                      // Typing indicator as the last item
                      if (_peerIsTyping && index == messages.length) {
                        return _buildTypingIndicator();
                      }
                      final message = messages[index];
                      final isMe =
                          message['sender_id'] == _currentUser!.id;
                      return _buildMessageBubble(
                        isMe: isMe,
                        text: message['message'],
                        imageUrl: message['image_url'],
                      );
                    },
                  );
                },
              ),
            ),
            _buildMessageInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: CupertinoColors.darkBackgroundGray,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TypingDot(delay: const Duration(milliseconds: 0)),
            const SizedBox(width: 4),
            _TypingDot(delay: const Duration(milliseconds: 200)),
            const SizedBox(width: 4),
            _TypingDot(delay: const Duration(milliseconds: 400)),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(
      {required bool isMe, String? text, String? imageUrl}) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe
              ? CupertinoColors.activeBlue
              : CupertinoColors.darkBackgroundGray,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft:
                isMe ? const Radius.circular(20) : Radius.zero,
            bottomRight:
                isMe ? Radius.zero : const Radius.circular(20),
          ),
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (imageUrl != null && imageUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GestureDetector(
                  onLongPress: () => _showImageOptions(imageUrl),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      width: 200,
                      height: 200,
                      fit: BoxFit.cover,
                      placeholder: (ctx, url) => const SizedBox(
                        width: 200,
                        height: 200,
                        child: Center(child: CupertinoActivityIndicator()),
                      ),
                      errorWidget: (ctx, url, err) => const SizedBox(
                        width: 200,
                        height: 120,
                        child: Center(
                          child:
                              Icon(CupertinoIcons.exclamationmark_triangle_fill),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (text != null && text.isNotEmpty)
              Text(
                text,
                style: const TextStyle(
                  color: CupertinoColors.white,
                  fontSize: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: CupertinoColors.systemBackground,
        border: Border(
          top: BorderSide(color: CupertinoColors.separator, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: _isUploading ? null : _pickImage,
            child: _isUploading
                ? const CupertinoActivityIndicator()
                : const Icon(CupertinoIcons.photo_on_rectangle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: CupertinoTextField(
              controller: _textController,
              placeholder: 'iMessage',
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: CupertinoColors.darkBackgroundGray,
                borderRadius: BorderRadius.circular(20),
              ),
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          const SizedBox(width: 8),
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => _sendMessage(message: _textController.text),
            child: const Icon(
              CupertinoIcons.arrow_up_circle_fill,
              size: 32,
              color: CupertinoColors.activeBlue,
            ),
          ),
        ],
      ),
    );
  }
}

// Animated typing dot
class _TypingDot extends StatefulWidget {
  final Duration delay;
  const _TypingDot({required this.delay});

  @override
  State<_TypingDot> createState() => _TypingDotState();
}

class _TypingDotState extends State<_TypingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    Future.delayed(widget.delay, () {
      if (mounted) _controller.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: 0.3 + (_animation.value * 0.7),
          child: Transform.translate(
            offset: Offset(0, -3 * _animation.value),
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: CupertinoColors.systemGrey,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      },
    );
  }
}
