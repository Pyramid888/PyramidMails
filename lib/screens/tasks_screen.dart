import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../task_store.dart';
import '../theme.dart';

class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = TaskStore.instance;
    return Scaffold(
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final items = store.items;
          return CustomScrollView(slivers: [
            const SliverAppBar.large(title: Text('Tâches')),
            if (items.isEmpty)
              const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('Aucune tâche.\nCréez-en depuis un message.', textAlign: TextAlign.center)))
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final t = items[i];
                      final due = t.dueDate == null ? null : DateFormat('d MMM y', 'fr_FR').format(t.dueDate!);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Dismissible(
                          key: ValueKey(t.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(kRadius)),
                            child: const Icon(Icons.delete_outline_rounded),
                          ),
                          onDismissed: (_) => store.remove(t),
                          child: Material(
                            color: cardColor(context),
                            borderRadius: BorderRadius.circular(kRadius),
                            clipBehavior: Clip.antiAlias,
                            child: CheckboxListTile(
                              value: t.done,
                              onChanged: (_) => store.toggle(t),
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(t.title,
                                  style: TextStyle(decoration: t.done ? TextDecoration.lineThrough : null)),
                              subtitle: Text([
                                if (due != null) 'Échéance : $due',
                                if (t.notes.isNotEmpty) t.notes,
                              ].join('\n')),
                              isThreeLine: due != null && t.notes.isNotEmpty,
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: items.length,
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
