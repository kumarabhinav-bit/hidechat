import 'package:flutter/cupertino.dart';
import '../widgets/join_now_modal.dart';
import 'chat_list_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // 0 = Chats, 1 = Settings (Join Now is index 1 in the tab bar but it's not a real page)
  int _selectedIndex = 0;

  void _onTabTapped(int index) {
    if (index == 1) {
      // Center "Join Now" button — show modal, don't switch tabs
      showCupertinoModalPopup(
        context: context,
        builder: (context) => const JoinNowModal(),
      );
      // Don't update _selectedIndex so the tab bar stays on the current selection
    } else {
      // Map tab bar index to page index: 0 → 0 (Chats), 2 → 1 (Settings)
      setState(() => _selectedIndex = index == 0 ? 0 : 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      child: Column(
        children: [
          Expanded(
            child: _selectedIndex == 0
                ? const ChatListScreen()
                : const SettingsScreen(),
          ),
          CupertinoTabBar(
            currentIndex: _selectedIndex == 0 ? 0 : 2,
            onTap: _onTabTapped,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(CupertinoIcons.chat_bubble_2_fill),
                label: 'Chats',
              ),
              BottomNavigationBarItem(
                icon: Icon(CupertinoIcons.person_add_solid),
                label: 'Join Now',
              ),
              BottomNavigationBarItem(
                icon: Icon(CupertinoIcons.settings_solid),
                label: 'Settings',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
