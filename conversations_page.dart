import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'config.dart';

class ConversationsPage extends StatefulWidget {
  final String userId;
  final bool isDarkMode;

  const ConversationsPage({
    super.key,
    required this.userId,
    required this.isDarkMode,
  });

  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  List<dynamic> _conversations = [];
  List<dynamic> _filteredConversations = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    try {
      final response = await http.get(
        Uri.parse(AppConfig.conversationsEndpoint(widget.userId)),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _conversations = data['conversations'];
          _filteredConversations = _conversations;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading conversations: $e');
      setState(() => _isLoading = false);
    }
  }

  void _searchConversations(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredConversations = _conversations;
      } else {
        _filteredConversations = _conversations.where((conv) {
          return conv['title'].toLowerCase().contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  Future<void> _deleteConversation(int conversationId, int index) async {
    try {
      final response = await http.delete(
        Uri.parse(AppConfig.deleteConversationEndpoint(conversationId)),
      );

      if (response.statusCode == 200) {
        setState(() {
          _filteredConversations.removeAt(index);
          _conversations.removeWhere((c) => c['conversation_id'] == conversationId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Conversation deleted')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ Failed to delete')),
      );
    }
  }

  Future<void> _renameConversation(int conversationId, int index, String currentTitle) async {
    final TextEditingController renameController = TextEditingController(text: currentTitle);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.isDarkMode ? Colors.grey[900] : Colors.white,
        title: Text(
          'Rename Conversation',
          style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
        ),
        content: TextField(
          controller: renameController,
          autofocus: true,
          style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
          decoration: InputDecoration(
            hintText: 'Enter new title',
            hintStyle: TextStyle(
              color: widget.isDarkMode ? Colors.white54 : Colors.black54,
            ),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(
                color: widget.isDarkMode ? Colors.white54 : Colors.black54,
              ),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(
                color: widget.isDarkMode ? Colors.white : Colors.black,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final title = renameController.text.trim();
              if (title.isNotEmpty) {
                Navigator.pop(context, title);
              }
            },
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    if (newTitle != null && newTitle.isNotEmpty) {
      try {
        final response = await http.put(
          Uri.parse(AppConfig.renameConversationEndpoint(conversationId, newTitle)),
        );

        if (response.statusCode == 200) {
          setState(() {
            _filteredConversations[index]['title'] = newTitle;
            final convIndex = _conversations.indexWhere((c) => c['conversation_id'] == conversationId);
            if (convIndex != -1) {
              _conversations[convIndex]['title'] = newTitle;
            }
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Conversation renamed')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('❌ Failed to rename')),
        );
      }
    }
  }

  void _showOptionsDialog(int conversationId, int index, String title) {
    final backgroundColor = widget.isDarkMode ? Colors.grey[900]! : Colors.white;
    final textColor = widget.isDarkMode ? Colors.white : Colors.black;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Text('Options', style: TextStyle(color: textColor)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit, color: Colors.blue),
              title: Text('Rename', style: TextStyle(color: textColor)),
              onTap: () {
                Navigator.pop(context);
                _renameConversation(conversationId, index, title);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _showDeleteConfirmation(conversationId, index);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(int conversationId, int index) {
    final backgroundColor = widget.isDarkMode ? Colors.grey[900]! : Colors.white;
    final textColor = widget.isDarkMode ? Colors.white : Colors.black;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Text('Delete Conversation', style: TextStyle(color: textColor)),
        content: Text(
          'Are you sure you want to delete this conversation?',
          style: TextStyle(color: textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteConversation(conversationId, index);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = widget.isDarkMode ? Colors.black : Colors.white;
    final textColor = widget.isDarkMode ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        title: const Text('My Conversations'),
      ),
      body: Column(
        children: [

          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: textColor),
              onChanged: _searchConversations,
              decoration: InputDecoration(
                hintText: 'Search conversations...',
                hintStyle: TextStyle(color: textColor.withOpacity(0.5)),
                prefixIcon: Icon(Icons.search, color: textColor),
                filled: true,
                fillColor: widget.isDarkMode ? Colors.grey[800] : Colors.grey[200],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          // CONVERSATIONS LIST
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredConversations.isEmpty
                ? Center(
              child: Text(
                _searchController.text.isEmpty
                    ? 'No conversations yet'
                    : 'No results found',
                style: TextStyle(color: textColor),
              ),
            )
                : ListView.builder(
              itemCount: _filteredConversations.length,
              itemBuilder: (context, index) {
                final conv = _filteredConversations[index];
                return ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(
                    conv['title'],
                    style: TextStyle(color: textColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    conv['created_at'],
                    style: TextStyle(color: textColor.withOpacity(0.6)),
                  ),
                  onTap: () async {
                    try {
                      final response = await http.get(
                        Uri.parse(AppConfig.conversationMessagesEndpoint(conv['conversation_id'])),
                      );

                      if (response.statusCode == 200) {
                        final data = jsonDecode(response.body);
                        final messages = data['messages'];

                        Navigator.pop(context, {
                          'conversation_id': conv['conversation_id'],
                          'messages': messages,
                          'title': conv['title'],
                        });
                      }
                    } catch (e) {
                      print('Error loading conversation: $e');
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Failed to load conversation')),
                      );
                    }
                  },

                  onLongPress: () {
                    _showOptionsDialog(
                      conv['conversation_id'],
                      index,
                      conv['title'],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}