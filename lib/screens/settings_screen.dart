import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show CircleAvatar, Divider;
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_screen_lock/flutter_screen_lock.dart';
import 'package:path_provider/path_provider.dart';
import '../main.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _currentUser = supabase.auth.currentUser;
  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  bool _isLockEnabled = false;
  bool _isIntruderSelfieEnabled = true;
  String? _currentPin;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _loadLockSettings();
  }

  Future<void> _loadLockSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _isLockEnabled = prefs.getBool('screen_lock_enabled') ?? false;
        _isIntruderSelfieEnabled = prefs.getBool('intruder_selfie_enabled') ?? true;
        _currentPin = prefs.getString('screen_lock_pin');
      });
    }
  }

  Future<void> _toggleLock(bool value) async {
    if (value && _currentPin == null) {
      // Must set a PIN first
      _showSetPinDialog();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('screen_lock_enabled', value);
    setState(() {
      _isLockEnabled = value;
    });
  }

  void _showSetPinDialog() {
    screenLockCreate(
      context: context,
      onConfirmed: (pin) async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('screen_lock_pin', pin);
        await prefs.setBool('screen_lock_enabled', true);
        if (mounted) {
          setState(() {
            _currentPin = pin;
            _isLockEnabled = true;
          });
          Navigator.pop(context);
        }
      },
      footer: const Padding(
        padding: EdgeInsets.only(top: 16),
        child: Text('Set a 4-digit PIN for Screen Lock'),
      ),
    );
  }

  void _showChangePinDialog() {
    if (_currentPin == null) {
      _showSetPinDialog();
      return;
    }

    screenLock(
      context: context,
      correctString: _currentPin!,
      onUnlocked: () {
        Navigator.pop(context);
        _showSetPinDialog();
      },
      title: const Text('Enter Current PIN'),
    );
  }

  Future<void> _fetchUserData() async {
    if (_currentUser == null) return;
    try {
      final data = await supabase
          .from('users')
          .select()
          .eq('id', _currentUser.id)
          .maybeSingle();
      if (mounted) {
        setState(() {
          _userData = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleLogout() async {
    await supabase.auth.signOut();
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pushReplacement(
        CupertinoPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  Future<void> _copyToken() async {
    if (_userData?['token'] == null) return;
    await Clipboard.setData(ClipboardData(text: _userData!['token']));
    if (mounted) {
      showCupertinoDialog(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Copied!'),
          content: const Text('Token copied to clipboard.'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            )
          ],
        ),
      );
    }
  }

  String _makeToken() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    return String.fromCharCodes(
      Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
    );
  }

  void _confirmRegenToken() {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Regenerate Token?'),
        content: const Text(
          'Your current token will stop working. Anyone trying to connect with the old token will fail. Continue?'),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(context);
              await _regenerateToken();
            },
            child: const Text('Regenerate'),
          ),
        ],
      ),
    );
  }

  Future<void> _regenerateToken() async {
    if (_currentUser == null) return;
    final newToken = _makeToken();
    try {
      await supabase
          .from('users')
          .update({'token': newToken})
          .eq('id', _currentUser.id);
      if (mounted) {
        setState(() {
          _userData = {...?_userData, 'token': newToken};
        });
        showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('Token Regenerated!'),
            content: Text('Your new token is: $newToken'),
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
      if (mounted) {
        showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('Error'),
            content: Text(e.toString()),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              )
            ],
          ),
        );
      }
    }
  }

  void _showEditUsername() {
    final controller =
        TextEditingController(text: _userData?['username'] ?? '');
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Edit Username'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            placeholder: 'Enter new username',
            autofocus: true,
            textCapitalization: TextCapitalization.words,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              final newName = controller.text.trim();
              Navigator.pop(context);
              if (newName.isEmpty) return;
              await _saveUsername(newName);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveUsername(String newName) async {
    if (_currentUser == null) return;
    try {
      await supabase
          .from('users')
          .update({'username': newName})
          .eq('id', _currentUser.id);
      if (mounted) {
        setState(() {
          _userData = {...?_userData, 'username': newName};
        });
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
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text('Settings')),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Settings'),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 32),
            const CircleAvatar(
              radius: 50,
              backgroundColor: CupertinoColors.activeBlue,
              child: Icon(
                CupertinoIcons.person_alt_circle_fill,
                size: 100,
                color: CupertinoColors.white,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _userData?['username'] ?? 'Anonymous User',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              _currentUser?.email ?? 'No email',
              textAlign: TextAlign.center,
              style: const TextStyle(color: CupertinoColors.systemGrey),
            ),
            const SizedBox(height: 40),
            // Profile section
            Container(
              decoration: BoxDecoration(
                color: CupertinoColors.darkBackgroundGray,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  CupertinoListTile(
                    title: const Text('Edit Username'),
                    leading: const Icon(CupertinoIcons.pencil,
                        color: CupertinoColors.activeBlue),
                    trailing: const Icon(CupertinoIcons.chevron_forward,
                        color: CupertinoColors.systemGrey),
                    onTap: _showEditUsername,
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 56),
                    child: Divider(height: 1, color: CupertinoColors.systemGrey6),
                  ),
                  CupertinoListTile(
                    title: const Text('Your Private Token'),
                    leading: const Icon(CupertinoIcons.lock_shield_fill,
                        color: CupertinoColors.systemGrey),
                    additionalInfo: Text(
                      _userData?['token'] ?? '...',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        color: CupertinoColors.activeBlue,
                        fontSize: 17,
                        letterSpacing: 2,
                      ),
                    ),
                    trailing: const Icon(CupertinoIcons.doc_on_clipboard,
                        color: CupertinoColors.systemGrey),
                    onTap: _copyToken,
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 56),
                    child: Divider(height: 1, color: CupertinoColors.systemGrey6),
                  ),
                  CupertinoListTile(
                    title: const Text('Regenerate Token',
                        style: TextStyle(color: CupertinoColors.systemOrange)),
                    leading: const Icon(CupertinoIcons.refresh_circled,
                        color: CupertinoColors.systemOrange),
                    trailing: const Icon(CupertinoIcons.chevron_forward,
                        color: CupertinoColors.systemGrey),
                    onTap: _confirmRegenToken,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Privacy & Security section
            const Padding(
              padding: EdgeInsets.only(left: 8, bottom: 8),
              child: Text(
                'PRIVACY & SECURITY',
                style: TextStyle(
                  fontSize: 13,
                  color: CupertinoColors.systemGrey,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: CupertinoColors.darkBackgroundGray,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  CupertinoListTile(
                    title: const Text('Screen Lock'),
                    leading: const Icon(CupertinoIcons.lock_shield,
                        color: CupertinoColors.systemGreen),
                    trailing: CupertinoSwitch(
                      value: _isLockEnabled,
                      onChanged: _toggleLock,
                    ),
                  ),
                  if (_isLockEnabled) ...[
                    const Padding(
                      padding: EdgeInsets.only(left: 56),
                      child: Divider(height: 1, color: CupertinoColors.systemGrey6),
                    ),
                    CupertinoListTile(
                      title: const Text('Intruder Selfie'),
                      leading: const Icon(CupertinoIcons.camera_viewfinder,
                          color: CupertinoColors.systemRed),
                      trailing: CupertinoSwitch(
                        value: _isIntruderSelfieEnabled,
                        onChanged: (val) async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('intruder_selfie_enabled', val);
                          setState(() => _isIntruderSelfieEnabled = val);
                        },
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 56),
                      child: Divider(height: 1, color: CupertinoColors.systemGrey6),
                    ),
                    CupertinoListTile(
                      title: const Text('View Intruder Photos'),
                      leading: const Icon(CupertinoIcons.photo_on_rectangle,
                          color: CupertinoColors.systemGrey),
                      trailing: const Icon(CupertinoIcons.chevron_forward,
                          color: CupertinoColors.systemGrey),
                      onTap: () {
                        Navigator.of(context).push(
                          CupertinoPageRoute(
                            builder: (context) => const IntruderPhotosScreen(),
                          ),
                        );
                      },
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 56),
                      child: Divider(height: 1, color: CupertinoColors.systemGrey6),
                    ),
                    CupertinoListTile(
                      title: const Text('Change PIN'),
                      leading: const Icon(CupertinoIcons.dial,
                          color: CupertinoColors.systemGrey),
                      trailing: const Icon(CupertinoIcons.chevron_forward,
                          color: CupertinoColors.systemGrey),
                      onTap: _showChangePinDialog,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Logout section
            Container(
              decoration: BoxDecoration(
                color: CupertinoColors.darkBackgroundGray,
                borderRadius: BorderRadius.circular(12),
              ),
              child: CupertinoListTile(
                title: const Text('Logout',
                    style: TextStyle(color: CupertinoColors.destructiveRed)),
                leading: const Icon(CupertinoIcons.square_arrow_right,
                    color: CupertinoColors.destructiveRed),
                onTap: () {
                  showCupertinoDialog(
                    context: context,
                    builder: (context) => CupertinoAlertDialog(
                      title: const Text('Logout'),
                      content: const Text('Are you sure you want to logout?'),
                      actions: [
                        CupertinoDialogAction(
                          isDefaultAction: true,
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                        CupertinoDialogAction(
                          isDestructiveAction: true,
                          onPressed: () {
                            Navigator.pop(context);
                            _handleLogout();
                          },
                          child: const Text('Logout'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class IntruderPhotosScreen extends StatefulWidget {
  const IntruderPhotosScreen({super.key});

  @override
  State<IntruderPhotosScreen> createState() => _IntruderPhotosScreenState();
}

class _IntruderPhotosScreenState extends State<IntruderPhotosScreen> {
  List<File> _photos = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final intruderDir = Directory('${directory.path}/intruders');
      if (await intruderDir.exists()) {
        final files = intruderDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.jpg'))
            .toList();
        files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
        setState(() {
          _photos = files;
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _deletePhoto(File file) async {
    await file.delete();
    _loadPhotos();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Intruder Photos'),
      ),
      child: SafeArea(
        child: _loading
            ? const Center(child: CupertinoActivityIndicator())
            : _photos.isEmpty
                ? const Center(
                    child: Text('No intruder photos yet.',
                        style: TextStyle(color: CupertinoColors.systemGrey)))
                : GridView.builder(
                    padding: const EdgeInsets.all(8),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: _photos.length,
                    itemBuilder: (context, index) {
                      final file = _photos[index];
                      return GestureDetector(
                        onTap: () {
                          showCupertinoDialog(
                            context: context,
                            builder: (ctx) => CupertinoAlertDialog(
                              title: const Text('Intruder Photo'),
                              content: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Image.file(file),
                              ),
                              actions: [
                                CupertinoDialogAction(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Close'),
                                ),
                                CupertinoDialogAction(
                                  isDestructiveAction: true,
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _deletePhoto(file);
                                  },
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(file, fit: BoxFit.cover),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
