import 'dart:async';

import 'package:collab_tasks/core/ui/responsive/responsive_breakpoints.dart';
import 'package:collab_tasks/core/ui/responsive/responsive_layout_builder.dart';
import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/settings/ui/screens/settings_screen/settings_screen.dart';
import 'package:collab_tasks/features/tasks/data/widgets/task_widget_bridge.dart';
import 'package:collab_tasks/features/tasks/ui/blocs/task_bloc/task_bloc.dart';
import 'package:collab_tasks/features/tasks/ui/blocs/task_bloc/task_event.dart';
import 'package:collab_tasks/features/tasks/ui/blocs/task_bloc/task_state.dart';
import 'package:collab_tasks/features/tasks/ui/screens/group_screen/group_screen.dart';
import 'package:collab_tasks/features/tasks/ui/screens/home_screen/home_tasks_screen.dart';
import 'package:collab_tasks/features/tasks/ui/widgets/task_widget_bloc_listener.dart';
import 'package:collab_tasks/features/working_groups/ui/widgets/groups_widget_bloc_listener.dart';
import 'package:collab_tasks/l10n/l10n_mixin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with L10nMixin {
  int _selectedIndex = 0;
  String? _lastWidgetLanguageCode;

  final List<Widget> _screens = [
    const HomeTasksScreen(),
    const GroupScreen(),
    const SettingsScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final languageCode = Localizations.localeOf(context).languageCode;
    if (_lastWidgetLanguageCode == languageCode) return;
    _lastWidgetLanguageCode = languageCode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(TaskWidgetBridge.updateWidgetLocale(languageCode));
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TaskBloc>(
      create: (context) {
        return getIt<TaskBloc>()..add(LoadTasksStarted());
      },
      child: TaskWidgetBlocListener(
        child: GroupsWidgetBlocListener(
          onOpenGroups: () {
            if (_selectedIndex != 1) {
              setState(() => _selectedIndex = 1);
            }
          },
          child: BlocListener<TaskBloc, TaskState>(
            listenWhen: (previous, current) =>
                previous.highlightedTaskVersion != current.highlightedTaskVersion,
            listener: (context, state) {
              if (_selectedIndex == 0) {
                return;
              }
              setState(() {
                _selectedIndex = 0;
              });
            },
            child: ResponsiveLayoutBuilder(
              breakpoint: ResponsiveBreakpoints.navigationRail,
              builder: (context, constraints, isWide) {
                return Scaffold(
                  body: Row(
                    children: [
                      if (isWide)
                        NavigationRail(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: _onItemTapped,
                          labelType: NavigationRailLabelType.all,
                          destinations: [
                            NavigationRailDestination(
                              icon: const Icon(Icons.home_outlined),
                              selectedIcon: const Icon(Icons.home),
                              label: Text(localization.home),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.group_outlined),
                              selectedIcon: const Icon(Icons.group),
                              label: Text(localization.groups),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.settings_outlined),
                              selectedIcon: const Icon(Icons.settings),
                              label: Text(localization.settings),
                            ),
                          ],
                        )
                      else
                        const SizedBox.shrink(),
                      Expanded(child: _screens[_selectedIndex]),
                    ],
                  ),
                  bottomNavigationBar: isWide
                      ? null
                      : BottomNavigationBar(
                          currentIndex: _selectedIndex,
                          onTap: _onItemTapped,
                          elevation: 12,
                          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                          selectedItemColor: Colors.indigo,
                          items: [
                            BottomNavigationBarItem(
                              icon: const Icon(Icons.home),
                              label: localization.home,
                            ),
                            BottomNavigationBarItem(
                              icon: const Icon(Icons.group),
                              label: localization.groups,
                            ),
                            BottomNavigationBarItem(
                              icon: const Icon(Icons.settings),
                              label: localization.settings,
                            ),
                          ],
                        ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
