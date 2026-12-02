import 'dart:async';

import 'package:collab_tasks/core/ui/responsive/responsive_breakpoints.dart';
import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/working_groups/domain/models/working_group.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_groups/working_groups_bloc.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_groups/working_groups_event.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_groups/working_groups_state.dart';
import 'package:collab_tasks/features/working_groups/ui/dialogs/create_group_dialog.dart';
import 'package:collab_tasks/features/working_groups/ui/screens/working_group_details_screen.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class WorkingGroupsScreen extends StatelessWidget {
  const WorkingGroupsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<WorkingGroupsBloc>()..add(const WorkingGroupsStarted()),
      child: const _WorkingGroupsView(),
    );
  }
}

class _WorkingGroupsView extends StatelessWidget {
  const _WorkingGroupsView();

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(localization.groups_toolbarTitle), centerTitle: false),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: ResponsiveBreakpoints.readableContentMaxWidth,
          ),
          child: BlocBuilder<WorkingGroupsBloc, WorkingGroupsState>(
            builder: (context, state) {
              return switch (state.status) {
                WorkingGroupsStatus.loading => const Center(child: CircularProgressIndicator()),
                WorkingGroupsStatus.error => Center(
                  child: Text(state.errorMessage ?? localization.groups_defaultErrorMessage),
                ),
                WorkingGroupsStatus.loaded =>
                  state.groups.isEmpty
                      ? _EmptyGroupsRefreshable(onRefresh: () => _onRefresh(context))
                      : _groupsListView(context, state.groups),
              };
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateGroupDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _onRefresh(BuildContext context) async {
    final completer = Completer<void>();
    context.read<WorkingGroupsBloc>().add(WorkingGroupsRefreshed(completer));
    await completer.future;
  }

  Widget _groupsListView(BuildContext context, List<WorkingGroup> groups) {
    return RefreshIndicator(
      onRefresh: () => _onRefresh(context),
      child: ListView.builder(
        itemCount: groups.length,
        itemBuilder: (_, index) => _WorkingGroupTile(group: groups[index]),
      ),
    );
  }

  Future<void> _showCreateGroupDialog(BuildContext context) async {
    final bloc = context.read<WorkingGroupsBloc>();

    final result = await showDialog<CreateGroupResult>(
      context: context,
      builder: (_) => const CreateGroupDialog(),
    );

    // Защита: проверяем, что данные получены, и что пользователь не закрыл экран во время ввода
    if (result != null && context.mounted) {
      bloc.add(WorkingGroupCreated(title: result.title, description: result.description));
    }
  }
}

class _WorkingGroupTile extends StatelessWidget {
  const _WorkingGroupTile({required this.group});

  final WorkingGroup group;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: _GroupAvatar(source: group.avatarSource),
        title: Text(group.title),
        subtitle: group.description.isEmpty ? null : Text(group.description),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          // TODO: Заменить на декларативный роутинг согласно AGENTS.md, когда будет настроишь GoRouter
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => WorkingGroupDetailsScreen(group: group)));
        },
      ),
    );
  }
}

class _GroupAvatar extends StatelessWidget {
  const _GroupAvatar({required this.source});

  final GroupAvatarSource source;

  @override
  Widget build(BuildContext context) {
    return switch (source) {
      NetworkAvatar(:final url) => CircleAvatar(backgroundImage: NetworkImage(url)),
      MemoryAvatar(:final bytes) => CircleAvatar(backgroundImage: MemoryImage(bytes)),
      DefaultAvatar() => const CircleAvatar(child: Icon(Icons.groups)),
    };
  }
}

class _EmptyGroups extends StatelessWidget {
  const _EmptyGroups();

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.groups, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            localization.groups_emptyGroupListTitle,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(localization.groups_emptyGroupListDescription),
        ],
      ),
    );
  }
}

class _EmptyGroupsRefreshable extends StatelessWidget {
  const _EmptyGroupsRefreshable({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return RefreshIndicator(
          onRefresh: onRefresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: const _EmptyGroups(),
            ),
          ),
        );
      },
    );
  }
}
