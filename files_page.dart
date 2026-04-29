import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'config.dart';  // ✅ ADDED

class FilesPage extends StatefulWidget {
  final String userId;
  final bool isDarkMode;

  const FilesPage({
    Key? key,
    required this.userId,
    required this.isDarkMode,
  }) : super(key: key);

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  List<dynamic> _files = [];
  List<dynamic> _filteredFiles = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  Color get _backgroundColor => widget.isDarkMode ? Colors.black : Colors.white;
  Color get _textColor => widget.isDarkMode ? Colors.white : Colors.black;
  Color get _cardColor => widget.isDarkMode ? Colors.grey[900]! : Colors.grey[100]!;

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
        Uri.parse(AppConfig.filesEndpoint(widget.userId)),  // ✅ USES CONFIG
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _files = List.from(data['files'] ?? []);
          _filteredFiles = List.from(_files);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _filterFiles() {
    final query = _searchController.text.toLowerCase().trim();
    setState(() {
      if (query.isEmpty) {
        _filteredFiles = List.from(_files);
      } else {
        _filteredFiles = _files.where((file) {
          final filename = (file['file_name'] ?? '').toString().toLowerCase();
          return filename.contains(query);
        }).toList();
      }
    });
  }

  Future<void> _openFile(String fileUrl, String filename) async {
    try {
      // 1. Show Loading Dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // 2. Standardize the URL using AppConfig
      // If fileUrl is just a path (e.g., "/file/123"), join it with the Base URL
      String fullUrl = fileUrl.startsWith('http')
          ? fileUrl
          : '${AppConfig.API_BASE_URL}${fileUrl.startsWith('/') ? '' : '/'}$fileUrl';

      print('📄 Attempting to download: $fullUrl');

      // 3. Perform the GET request
      final response = await http.get(Uri.parse(fullUrl));

      // 4. Pop the loading dialog immediately after the request finishes
      if (Navigator.canPop(context)) Navigator.pop(context);

      if (response.statusCode == 200) {
        final bytes = response.bodyBytes;
        final dir = await getApplicationDocumentsDirectory();

        // Ensure we only use the actual filename, not a path
        String justFilename = filename.split('/').last;
        final file = File('${dir.path}/$justFilename');

        // 5. Write file to local storage
        await file.writeAsBytes(bytes);
        print('✅ Saved to: ${file.path}');

        // 6. Open the file
        final result = await OpenFilex.open(file.path);

        if (result.type != ResultType.done) {
          _showSnackBar('Could not open file: ${result.message}', Colors.orange);
        }
      } else {
        print('❌ Server Error: ${response.statusCode}');
        _showSnackBar('File not found (Status: ${response.statusCode})', Colors.red);
      }
    } catch (e) {
      // Ensure loading dialog is closed on error
      if (Navigator.canPop(context)) Navigator.pop(context);

      print('❌ Catch Error: $e');
      _showSnackBar('Error: $e', Colors.red);
    }
  }

// Helper to keep code clean
  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _deleteFile(int fileId, String filename) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardColor,
        title: Text('Delete File?', style: TextStyle(color: _textColor)),
        content: Text(
          'Are you sure you want to delete "$filename"?',
          style: TextStyle(color: _textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await http.post(
        Uri.parse('${AppConfig.API_BASE_URL}/delete_file/$fileId'),
      );

      final data = jsonDecode(response.body);

      if (data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ File deleted'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadFiles();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ${data['error'] ?? 'Could not delete file'}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _renameFile(int fileId, String currentName) async {
    final controller = TextEditingController(text: currentName);

    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardColor,
        title: Text('Rename File', style: TextStyle(color: _textColor)),
        content: TextField(
          controller: controller,
          style: TextStyle(color: _textColor),
          decoration: InputDecoration(
            hintText: 'Enter new name',
            hintStyle: TextStyle(color: _textColor.withOpacity(0.5)),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: _textColor.withOpacity(0.3)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                Navigator.pop(context, name);
              }
            },
            child: Text('Rename'),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty && newName != currentName) {
      try {
        final response = await http.post(
          Uri.parse('${AppConfig.API_BASE_URL}/rename_file/$fileId?new_name=$newName'),
        );

        final data = jsonDecode(response.body);

        if (data['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ File renamed'),
              backgroundColor: Colors.green,
            ),
          );
          await _loadFiles();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ ${data['error'] ?? 'Could not rename file'}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _showFileOptions(dynamic file) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.edit, color: Colors.blue),
              title: Text('Rename', style: TextStyle(color: _textColor)),
              onTap: () {
                Navigator.pop(context);
                _renameFile(file['file_id'], file['file_name'] ?? 'Unnamed');
              },
            ),
            ListTile(
              leading: Icon(Icons.delete, color: Colors.red),
              title: Text('Delete', style: TextStyle(color: _textColor)),
              onTap: () {
                Navigator.pop(context);
                _deleteFile(file['file_id'], file['file_name'] ?? 'Unnamed');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        title: const Text('My Files'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadFiles,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: _textColor),
              decoration: InputDecoration(
                hintText: 'Search files...',
                hintStyle: TextStyle(color: _textColor.withOpacity(0.5)),
                prefixIcon: Icon(Icons.search, color: _textColor),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                  icon: Icon(Icons.clear, color: _textColor),
                  onPressed: () {
                    _searchController.clear();
                  },
                )
                    : null,
                filled: true,
                fillColor: _cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator())
                : _filteredFiles.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _searchController.text.isEmpty
                        ? Icons.folder_open
                        : Icons.search_off,
                    size: 80,
                    color: _textColor.withOpacity(0.3),
                  ),
                  SizedBox(height: 16),
                  Text(
                    _searchController.text.isEmpty
                        ? 'No files yet'
                        : 'No files found',
                    style: TextStyle(
                      color: _textColor.withOpacity(0.6),
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            )
                : ListView.builder(
              itemCount: _filteredFiles.length,
              itemBuilder: (context, index) {
                final file = _filteredFiles[index];
                final fileType = file['file_type'] ?? 'unknown';
                final filename = file['file_name'] ?? 'Unnamed file';
                final createdAt = file['created_at'] ?? 'Unknown';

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
                  margin: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: _cardColor,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: iconColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, color: iconColor, size: 32),
                    ),
                    title: Text(
                      filename,
                      style: TextStyle(
                        color: _textColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      createdAt.toString(),
                      style: TextStyle(
                        color: _textColor.withOpacity(0.6),
                        fontSize: 12,
                      ),
                    ),
                    trailing: IconButton(
                      icon: Icon(Icons.more_vert, color: _textColor),
                      onPressed: () => _showFileOptions(file),
                    ),
                    onTap: () => _openFile(
                      file['file_url'] ?? '',
                      filename,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}