import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../../domain/entities/user_entity.dart';
import '../../blocs/user/user_bloc.dart';
import '../../blocs/user/user_event.dart';
import '../../blocs/user/user_state.dart';

/// Dialog for searching users by username
class UserSearchDialog extends StatefulWidget {
  final Function(UserEntity) onUserSelected;

  const UserSearchDialog({
    super.key,
    required this.onUserSelected,
  });

  @override
  State<UserSearchDialog> createState() => _UserSearchDialogState();
}

class _UserSearchDialogState extends State<UserSearchDialog> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => di.sl<UserBloc>(),
      child: Builder(
        builder: (blocContext) {
          return GestureDetector(
            onTap: () => FocusScope.of(blocContext).unfocus(),
            behavior: HitTestBehavior.opaque,
            child: Dialog(
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                height: MediaQuery.of(context).size.height * 0.7,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Search field
                    TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Поиск по username...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                blocContext.read<UserBloc>().add(const UserSearchCleared());
                              },
                            )
                          : null,
                      border: const OutlineInputBorder(),
                    ),
                    autofocus: true,
                    onChanged: (value) {
                      // Обновляем suffixIcon
                      setState(() {});
                      // Отправляем событие в BLoC - debounce обрабатывается внутри BLoC
                      if (value.trim().isEmpty) {
                        blocContext.read<UserBloc>().add(const UserSearchCleared());
                      } else {
                        blocContext.read<UserBloc>().add(UserSearchRequested(query: value));
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  // Results
                  Expanded(
                    child: BlocBuilder<UserBloc, UserState>(
                      builder: (context, state) {
                        if (state.status == UserSearchStatus.initial) {
                          return const Center(
                            child: Text('Введите username для поиска'),
                          );
                        }

                        if (state.status == UserSearchStatus.searching) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        if (state.status == UserSearchStatus.error) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 48,
                                  color: Colors.red[300],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  state.errorMessage ?? 'Ошибка поиска',
                                  style: TextStyle(color: Colors.red[300]),
                                ),
                              ],
                            ),
                          );
                        }

                        if (state.users.isEmpty) {
                          return const Center(
                            child: Text('Пользователи не найдены'),
                          );
                        }

                        return ListView.builder(
                          itemCount: state.users.length,
                          itemBuilder: (context, index) {
                            final user = state.users[index];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                child: Text(
                                  user.name[0].toUpperCase(),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              title: Text(user.name),
                              subtitle: Text('@${user.username}'),
                              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                              onTap: () {
                                widget.onUserSelected(user);
                                // Caller is responsible for closing the dialog (e.g. Navigator.pop).
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        },
      ),
    );
  }
}
