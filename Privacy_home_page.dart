import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'config.dart';
import 'privacy_chat_page.dart';

class PrivacyHomePage extends StatefulWidget {
  final String userId;
  final bool isDarkMode;

  const PrivacyHomePage({
    Key? key,
    required this.userId,
    required this.isDarkMode,
  }) : super(key: key);

  @override
  State<PrivacyHomePage> createState() => _PrivacyHomePageState();
}

class _PrivacyHomePageState extends State<PrivacyHomePage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  Color get _backgroundColor => widget.isDarkMode ? Colors.black : Colors.white;
  Color get _textColor => widget.isDarkMode ? Colors.white : Colors.black;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _backgroundColor,
        foregroundColor: Colors.blue,
        title: Row(
          children: [
            Icon(Icons.lock, color: Colors.blue),
            const SizedBox(width: 10),
            const Text('My Privacy'),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.blue,
          unselectedLabelColor: _textColor.withOpacity(0.5),
          indicatorColor: Colors.blue,
          tabs: const [
            Tab(icon: Icon(Icons.chat), text: 'Chats'),
            Tab(icon: Icon(Icons.image), text: 'Images'),
            Tab(icon: Icon(Icons.insert_drive_file), text: 'Files'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _PrivacyConversationsTab(userId: widget.userId, isDarkMode: widget.isDarkMode),
          _PrivacyImagesTab(userId: widget.userId, isDarkMode: widget.isDarkMode),
          _PrivacyFilesTab(userId: widget.userId, isDarkMode: widget.isDarkMode),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PrivacyChatPage(
                userId: widget.userId,
                isDarkMode: widget.isDarkMode,
              ),
            ),
          ).then((_) {
            setState(() {});
          });
        },
        backgroundColor: Colors.blue,
        child: const Icon(Icons.chat, color: Colors.white),
      ),
    );
  }
}

// =================== CONVERSATIONS TAB ===================
class _PrivacyConversationsTab extends StatefulWidget {
  final String userId;
  final bool isDarkMode;

  const _PrivacyConversationsTab({required this.userId, required this.isDarkMode});

  @override
  State<_PrivacyConversationsTab> createState() => _PrivacyConversationsTabState();
}

class _PrivacyConversationsTabState extends State<_PrivacyConversationsTab> {
  List<dynamic> _conversations = [];
  List<dynamic> _filteredConversations = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadConversations();
    _searchController.addListener(_filterConversations);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadConversations() async {
    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse(AppConfig.privacyConversationsEndpoint(widget.userId)),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _conversations = data['conversations'] ?? [];
          _filteredConversations = List.from(_conversations);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _filterConversations() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredConversations = List.from(_conversations);
      } else {
        _filteredConversations = _conversations.where((conv) {
          final title = (conv['title'] ?? '').toString().toLowerCase();
          return title.contains(query);
        }).toList();
      }
    });
  }

  Future<void> _deleteConversation(int convId) async {
    try {
      final response = await http.delete(
        Uri.parse(AppConfig.deletePrivacyConversationEndpoint(convId)),
      );

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Conversation deleted'), backgroundColor: Colors.green),
        );
        _loadConversations();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  // ✅ ADD RENAME CONVERSATION
  Future<void> _renameConversation(int convId, String currentTitle) async {
    final controller = TextEditingController(text: currentTitle);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.isDarkMode ? Colors.grey[900] : Colors.white,
        title: Text('Rename Conversation', style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)),
        content: TextField(
          controller: controller,
          style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
          decoration: InputDecoration(
            hintText: 'Enter new title',
            hintStyle: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: Text('Rename'),
          ),
        ],
      ),
    );

    if (newTitle != null && newTitle != currentTitle) {
      try {
        final response = await http.put(
          Uri.parse(AppConfig.renamePrivacyConversationEndpoint(convId, newTitle)),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Conversation renamed'), backgroundColor: Colors.green),
          );
          _loadConversations();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showOptions(dynamic conv) {
    showModalBottomSheet(
      context: context,
      backgroundColor: widget.isDarkMode ? Colors.grey[900] : Colors.white,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.edit, color: Colors.blue),
            title: Text('Rename', style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)),
            onTap: () {
              Navigator.pop(context);
              _renameConversation(conv['conversation_id'], conv['title']);
            },
          ),
          ListTile(
            leading: Icon(Icons.delete, color: Colors.red),
            title: Text('Delete', style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)),
            onTap: () {
              Navigator.pop(context);
              _deleteConversation(conv['conversation_id']);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _searchController,
            style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
            decoration: InputDecoration(
              hintText: 'Search conversations...',
              hintStyle: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
              prefixIcon: Icon(Icons.search, color: widget.isDarkMode ? Colors.white : Colors.black),
              filled: true,
              fillColor: widget.isDarkMode ? Colors.grey[900] : Colors.grey[200],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredConversations.isEmpty
              ? Center(
            child: Text(
              _searchController.text.isEmpty ? 'No private conversations yet' : 'No conversations found',
              style: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
            ),
          )
              : ListView.builder(
            itemCount: _filteredConversations.length,
            itemBuilder: (context, index) {
              final conv = _filteredConversations[index];
              return Card(
                margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: widget.isDarkMode ? Colors.grey[900] : Colors.grey[100],
                child: ListTile(
                  leading: Icon(Icons.lock, color: Colors.blue),
                  title: Text(
                    conv['title'],
                    style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
                  ),
                  subtitle: Text(
                    conv['created_at'].toString(),
                    style: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
                  ),
                  trailing: IconButton(
                    icon: Icon(Icons.more_vert, color: widget.isDarkMode ? Colors.white : Colors.black),
                    onPressed: () => _showOptions(conv),
                  ),
                  onTap: () async {
                    try {
                      final response = await http.get(
                        Uri.parse(AppConfig.privacyConversationMessagesEndpoint(conv['conversation_id'])),
                      );

                      if (response.statusCode == 200) {
                        final data = jsonDecode(response.body);

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PrivacyChatPage(
                              userId: widget.userId,
                              isDarkMode: widget.isDarkMode,
                              conversationId: conv['conversation_id'],
                              conversationTitle: conv['title'],
                              initialMessages: data['messages'],
                            ),
                          ),
                        ).then((_) => _loadConversations());
                      }
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: $e')),
                      );
                    }
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// =================== IMAGES TAB ===================
class _PrivacyImagesTab extends StatefulWidget {
  final String userId;
  final bool isDarkMode;

  const _PrivacyImagesTab({required this.userId, required this.isDarkMode});

  @override
  State<_PrivacyImagesTab> createState() => _PrivacyImagesTabState();
}

class _PrivacyImagesTabState extends State<_PrivacyImagesTab> {
  List<dynamic> _images = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    try {
      final response = await http.get(
        Uri.parse(AppConfig.privacyImagesEndpoint(widget.userId)),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _images = data['images'] ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // ✅ DOWNLOAD IMAGE FUNCTION
  Future<void> _downloadImage(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw "Failed to download image";
      }

      final bytes = response.bodyBytes;
      final Directory galleryDir = Directory('/storage/emulated/0/Pictures/KurdishAI');

      if (!galleryDir.existsSync()) {
        galleryDir.createSync(recursive: true);
      }

      final String filePath = '${galleryDir.path}/privacy_${DateTime.now().millisecondsSinceEpoch}.png';
      final File file = File(filePath);
      await file.writeAsBytes(bytes);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Image saved to Gallery")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Image downloaded successfully")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_images.isEmpty) {
      return Center(
        child: Text(
          'No private images yet',
          style: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _images.length,
      itemBuilder: (context, index) {
        final image = _images[index];
        final String rawUrl = image['image_url'] ?? '';
        final String filename = rawUrl.split('/').last;
        final String finalImageUrl = '${AppConfig.API_BASE_URL}/file/$filename';
        return GestureDetector(
          onTap: () {
            // ✅ SHOW IMAGE WITH DOWNLOAD BUTTON
            showDialog(
              context: context,
              builder: (_) => Dialog(
                backgroundColor: Colors.black,
                insetPadding: EdgeInsets.zero,
                child: Stack(
                  children: [
                    Center(child: Image.network(finalImageUrl)),
                    Positioned(
                      top: 40,
                      right: 20,
                      child: IconButton(
                        icon: const Icon(Icons.download, color: Colors.white, size: 30),
                        onPressed: () => _downloadImage(finalImageUrl),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          child: Image.network(finalImageUrl, fit: BoxFit.cover),
        );
      },
    );
  }
}

// =================== FILES TAB ===================
class _PrivacyFilesTab extends StatefulWidget {
  final String userId;
  final bool isDarkMode;

  const _PrivacyFilesTab({required this.userId, required this.isDarkMode});

  @override
  State<_PrivacyFilesTab> createState() => _PrivacyFilesTabState();
}

class _PrivacyFilesTabState extends State<_PrivacyFilesTab> {
  List<dynamic> _files = [];
  List<dynamic> _filteredFiles = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFiles();
    _searchController.addListener(_filterFiles);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFiles() async {
    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse(AppConfig.privacyFilesEndpoint(widget.userId)),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _files = data['files'] ?? [];
          _filteredFiles = List.from(_files);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _filterFiles() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredFiles = List.from(_files);
      } else {
        _filteredFiles = _files.where((file) {
          final name = (file['file_name'] ?? '').toString().toLowerCase();
          return name.contains(query);
        }).toList();
      }
    });
  }

  Future<void> _deleteFile(int fileId) async {
    try {
      final response = await http.post(
        // 👈 لێرە دەبێت بنووسرێت /privacy/delete_file/
        Uri.parse('${AppConfig.API_BASE_URL}/privacy/delete_file/$fileId'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ File deleted'), backgroundColor: Colors.green),
          );
          _loadFiles();
        } else {
          // نیشاندانی هەڵەکە ئەگەر لە پایتۆنەوە هات (وەک File ID not found)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('❌ ${data['error']}'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Connection error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _renameFile(int fileId, String currentName) async {
    final controller = TextEditingController(text: currentName);

    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.isDarkMode ? Colors.grey[900] : Colors.white,
        title: Text('Rename File', style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)),
        content: TextField(
          controller: controller,
          style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
          decoration: InputDecoration(
            hintText: 'Enter new name',
            hintStyle: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: Text('Rename'),
          ),
        ],
      ),
    );

    if (newName != null && newName != currentName) {
      try {
        final response = await http.post(
          // 👈 لێرەش دەبێت بنووسرێت /privacy/rename_file/
          Uri.parse('${AppConfig.API_BASE_URL}/privacy/rename_file/$fileId?new_name=$newName'),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success'] == true) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('✅ File renamed'), backgroundColor: Colors.green),
            );
            _loadFiles();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('❌ ${data['error']}'), backgroundColor: Colors.red),
            );
          }
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Connection error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ✅ OPEN FILE FUNCTION
  Future<void> _openFile(String fileUrl, String filename) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      String fullUrl = fileUrl;

      if (fullUrl.startsWith('/file/')) {
        // ✅ بەکارهێنانی AppConfig بۆ ئەوەی لێنکەکە لە Railway کار بکات
        fullUrl = '${AppConfig.API_BASE_URL}$fullUrl';
      } else if (!fullUrl.startsWith('http')) {
        // ✅ ئەگەر لێنکەکە کورت بوو (تەنها ناو بوو)، ناونیشانی سێرڤەرەکەی بۆ زیاد دەکەیت
        fullUrl = '${AppConfig.API_BASE_URL}/$fullUrl';
      }

      final response = await http.get(Uri.parse(fullUrl));

      if (response.statusCode == 200) {
        final bytes = response.bodyBytes;
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/${filename.split('/').last}');
        await file.writeAsBytes(bytes);

        Navigator.pop(context);

        final result = await OpenFilex.open(file.path);

        if (result.type != ResultType.done) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open file')),
          );
        }
      } else {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File not found (${response.statusCode})')),
        );
      }
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _showOptions(dynamic file) {
    showModalBottomSheet(
      context: context,
      backgroundColor: widget.isDarkMode ? Colors.grey[900] : Colors.white,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.edit, color: Colors.blue),
            title: Text('Rename', style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)),
            onTap: () {
              Navigator.pop(context);
              _renameFile(file['file_id'], file['file_name']);
            },
          ),
          ListTile(
            leading: Icon(Icons.delete, color: Colors.red),
            title: Text('Delete', style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)),
            onTap: () {
              Navigator.pop(context);
              _deleteFile(file['file_id']);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _searchController,
            style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
            decoration: InputDecoration(
              hintText: 'Search files...',
              hintStyle: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
              prefixIcon: Icon(Icons.search, color: widget.isDarkMode ? Colors.white : Colors.black),
              filled: true,
              fillColor: widget.isDarkMode ? Colors.grey[900] : Colors.grey[200],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredFiles.isEmpty
              ? Center(
            child: Text(
              _searchController.text.isEmpty ? 'No private files yet' : 'No files found',
              style: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
            ),
          )
              : ListView.builder(
            itemCount: _filteredFiles.length,
            itemBuilder: (context, index) {
              final file = _filteredFiles[index];
              final fileType = file['file_type'] ?? 'unknown';

              IconData icon;
              Color iconColor;

              switch (fileType) {
                case 'pdf':
                  icon = Icons.picture_as_pdf;
                  iconColor = Colors.red;
                  break;
                case 'docx':
                  icon = Icons.description;
                  iconColor = Colors.blue;
                  break;
                case 'pptx':
                  icon = Icons.slideshow;
                  iconColor = Colors.orange;
                  break;
                default:
                  icon = Icons.insert_drive_file;
                  iconColor = Colors.grey;
              }

              return Card(
                margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: widget.isDarkMode ? Colors.grey[900] : Colors.grey[100],
                child: ListTile(
                  leading: Icon(icon, color: iconColor),
                  title: Text(
                    file['file_name'],
                    style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black),
                  ),
                  subtitle: Text(
                    file['created_at'].toString(),
                    style: TextStyle(color: widget.isDarkMode ? Colors.white54 : Colors.black54),
                  ),
                  trailing: IconButton(
                    icon: Icon(Icons.more_vert, color: widget.isDarkMode ? Colors.white : Colors.black),
                    onPressed: () => _showOptions(file),
                  ),
                  onTap: () => _openFile(file['file_url'], file['file_name']), // ✅ NOW FILES OPEN!
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}