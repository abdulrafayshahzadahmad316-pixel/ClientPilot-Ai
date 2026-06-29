import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'thumbnail_helper.dart' if (dart.library.html) 'thumbnail_helper_web.dart' as helper;
import '../gallery/gallery_provider.dart';

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _picker = ImagePicker();
  
  // Single Upload State
  Uint8List? _selectedImageBytes;
  String? _selectedImageName;
  final _titleController = TextEditingController();
  String _selectedCategory = 'Nature';
  
  // Bulk Upload State
  List<XFile> _bulkSelectedImages = [];
  bool _isBulkProcessing = false;
  int _bulkProgress = 0;
  String _bulkCategory = 'Nature';

  bool _isProcessing = false;
  final List<String> _categories = ['Nature', 'Architecture', 'Abstract', 'People', 'Technology'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  Future<void> _pickImage({bool forReplace = false, String? imageId, String? oldUrl}) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
    if (image != null) {
      final bytes = await image.readAsBytes();
      if (forReplace && imageId != null && oldUrl != null) {
        await _replaceImage(imageId, oldUrl, bytes, image.name);
      } else {
        setState(() {
          _selectedImageBytes = bytes;
          _selectedImageName = image.name;
        });
      }
    }
  }

  Future<void> _pickMultiImage() async {
    final List<XFile> images = await _picker.pickMultiImage(imageQuality: 100);
    if (images.isNotEmpty) {
      setState(() {
        _bulkSelectedImages = images;
      });
    }
  }

  Future<int> _getNextSequenceNumber() async {
    final response = await Supabase.instance.client
        .from('images')
        .select('title');
    
    int maxNum = 0;
    final regex = RegExp(r'#(\d+)');
    
    for (var item in (response as List)) {
      final match = regex.firstMatch(item['title'] ?? '');
      if (match != null) {
        final num = int.parse(match.group(1)!);
        if (num > maxNum) maxNum = num;
      }
    }
    return maxNum + 1;
  }

  Future<void> _uploadImage() async {
    if (_selectedImageBytes == null || _titleController.text.isEmpty) {
      _showSnackBar('Please select a 4K image and enter a title', isError: true);
      return;
    }

    setState(() => _isProcessing = true);

    try {
      await _processSingleUpload(
        bytes: _selectedImageBytes!,
        name: _selectedImageName ?? 'image.jpg',
        title: _titleController.text,
        category: _selectedCategory,
      );

      _showSnackBar('Image uploaded successfully!', isError: false);
      setState(() {
        _selectedImageBytes = null;
        _selectedImageName = null;
        _titleController.clear();
      });
      ref.invalidate(imagesProvider);
    } catch (e) {
      _showSnackBar('Upload failed: $e', isError: true);
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _uploadBulkImages() async {
    if (_bulkSelectedImages.isEmpty) {
      _showSnackBar('Please select images first', isError: true);
      return;
    }

    setState(() {
      _isBulkProcessing = true;
      _bulkProgress = 0;
    });

    try {
      int nextNum = await _getNextSequenceNumber();
      
      for (var xFile in _bulkSelectedImages) {
        final bytes = await xFile.readAsBytes();
        final title = 'Audopix #$nextNum';
        
        await _processSingleUpload(
          bytes: bytes,
          name: xFile.name,
          title: title,
          category: _bulkCategory,
        );
        
        nextNum++;
        setState(() => _bulkProgress++);
      }

      _showSnackBar('Bulk upload of ${_bulkSelectedImages.length} images completed!', isError: false);
      setState(() {
        _bulkSelectedImages = [];
      });
      ref.invalidate(imagesProvider);
    } catch (e) {
      _showSnackBar('Bulk upload failed at image $_bulkProgress: $e', isError: true);
    } finally {
      setState(() => _isBulkProcessing = false);
    }
  }

  Future<void> _processSingleUpload({
    required Uint8List bytes,
    required String name,
    required String title,
    required String category,
  }) async {
    final extension = name.split('.').last;
    final baseName = '${DateTime.now().millisecondsSinceEpoch}_${title.replaceAll(' ', '_').replaceAll('#', 'No')}';
    final fileName = '$baseName.$extension';
    final thumbName = '${baseName}_thumb.jpg';
    
    final storageRef = Supabase.instance.client.storage.from('gallery');
    
    // 1. Generate Thumbnail
    final thumbnailBytes = await helper.generateThumbnail(bytes);
    
    // 2. Upload Original
    await storageRef.uploadBinary(fileName, bytes);
    final publicUrl = storageRef.getPublicUrl(fileName);

    // 3. Upload Thumbnail
    await storageRef.uploadBinary(thumbName, thumbnailBytes);
    final thumbUrl = storageRef.getPublicUrl(thumbName);

    // 4. Save to Database
    await Supabase.instance.client.from('images').insert({
      'title': title,
      'category': category,
      'url': publicUrl,
      'thumbnail_url': thumbUrl,
      'is_downloaded': false,
    });
  }

  Future<void> _deleteAllImages() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: const Text('Delete ALL Images?', style: TextStyle(color: Colors.redAccent)),
        content: const Text('This will delete all images from the gallery and storage. This cannot be undone!'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('WIPE EVERYTHING'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isProcessing = true);
    try {
      // 1. Get all file names from Storage
      final List<FileObject> files = await Supabase.instance.client.storage.from('gallery').list();
      if (files.isNotEmpty) {
        final fileNames = files.map((f) => f.name).toList();
        await Supabase.instance.client.storage.from('gallery').remove(fileNames);
      }

      // 2. Clear Database
      await Supabase.instance.client.from('images').delete().neq('id', '00000000-0000-0000-0000-000000000000');

      _showSnackBar('All images deleted successfully!');
      ref.invalidate(imagesProvider);
    } catch (e) {
      _showSnackBar('Wipe failed: $e', isError: true);
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _deleteImage(String id, String url) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Image?'),
        content: const Text('This will permanently remove this image.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isProcessing = true);
    try {
      final uri = Uri.parse(url);
      final fileName = uri.pathSegments.last;
      
      // Also delete thumbnail
      final thumbName = fileName.replaceFirst(RegExp(r'\.(jpg|png|jpeg|webp)$'), '_thumb.jpg');

      await Supabase.instance.client.storage.from('gallery').remove([fileName, thumbName]);
      await Supabase.instance.client.from('images').delete().eq('id', id);

      _showSnackBar('Image deleted successfully');
      ref.invalidate(imagesProvider);
    } catch (e) {
      _showSnackBar('Delete failed: $e', isError: true);
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _replaceImage(String id, String oldUrl, Uint8List newBytes, String newName) async {
    setState(() => _isProcessing = true);
    try {
      final uri = Uri.parse(oldUrl);
      final oldFileName = uri.pathSegments.last;
      
      final extension = newName.split('.').last;
      final newFileName = 'replaced_${DateTime.now().millisecondsSinceEpoch}.$extension';
      
      await Supabase.instance.client.storage.from('gallery').uploadBinary(newFileName, newBytes);
      final newPublicUrl = Supabase.instance.client.storage.from('gallery').getPublicUrl(newFileName);

      await Supabase.instance.client.from('images').update({'url': newPublicUrl}).eq('id', id);
      await Supabase.instance.client.storage.from('gallery').remove([oldFileName]);

      _showSnackBar('Image replaced successfully');
      ref.invalidate(imagesProvider);
    } catch (e) {
      _showSnackBar('Replace failed: $e', isError: true);
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
        actions: [
          if (_tabController.index == 2)
            IconButton(
              icon: const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent),
              onPressed: _deleteAllImages,
              tooltip: 'Delete All Images',
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          onTap: (index) => setState(() {}),
          indicatorColor: const Color(0xFF6C3EF4),
          tabs: const [
            Tab(icon: Icon(Icons.upload_file), text: 'Single'),
            Tab(icon: Icon(Icons.auto_awesome_motion_rounded), text: 'Bulk'),
            Tab(icon: Icon(Icons.settings_suggest_rounded), text: 'Manage'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildUploadTab(),
          _buildBulkTab(),
          _buildManageTab(),
        ],
      ),
    );
  }

  Widget _buildUploadTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildImagePickerBox(),
          const SizedBox(height: 24),
          _buildTextField(_titleController, 'Image Title', Icons.title),
          const SizedBox(height: 16),
          _buildCategoryDropdown(
            value: _selectedCategory,
            onChanged: (val) => setState(() => _selectedCategory = val!),
          ),
          const SizedBox(height: 32),
          _buildActionButton('Upload to Gallery', _uploadImage, isLoading: _isProcessing),
        ],
      ),
    );
  }

  Widget _buildBulkTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: _isBulkProcessing ? null : _pickMultiImage,
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: _bulkSelectedImages.isNotEmpty
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.collections_rounded, size: 48, color: Color(0xFF6C3EF4)),
                        const SizedBox(height: 12),
                        Text('${_bulkSelectedImages.length} images selected', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        TextButton(onPressed: _pickMultiImage, child: const Text('Change Selection')),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_to_photos_rounded, size: 64, color: Color(0xFF6C3EF4)),
                        const SizedBox(height: 16),
                        Text('Select Multiple 4K Images', style: TextStyle(color: Colors.grey[400])),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 24),
          _buildCategoryDropdown(
            value: _bulkCategory,
            onChanged: (val) => setState(() => _bulkCategory = val!),
          ),
          const SizedBox(height: 32),
          if (_isBulkProcessing) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: _bulkSelectedImages.isEmpty ? 0 : _bulkProgress / _bulkSelectedImages.length,
                minHeight: 12,
                backgroundColor: Colors.white10,
                color: const Color(0xFF6C3EF4),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Uploading $_bulkProgress of ${_bulkSelectedImages.length}...',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ] else
            _buildActionButton(
              'Start Bulk Upload',
              _uploadBulkImages,
              isLoading: _isBulkProcessing,
            ),
          const SizedBox(height: 16),
          const Text(
            'Titles will be auto-generated sequentially (e.g., Cosmic Glow #201).',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildManageTab() {
    final imagesAsync = ref.watch(imagesProvider(null));

    return imagesAsync.when(
      data: (images) => images.isEmpty 
        ? const Center(child: Text('No images uploaded yet.'))
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: images.length,
            itemBuilder: (context, index) {
              final img = images[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                color: Colors.white.withValues(alpha: 0.05),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(img.thumbnailUrl ?? img.url, width: 60, height: 60, fit: BoxFit.cover),
                  ),
                  title: Text(img.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(img.category, style: TextStyle(color: Colors.grey[400])),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.cached, color: Color(0xFFF4A83E)),
                        onPressed: () => _pickImage(forReplace: true, imageId: img.id, oldUrl: img.url),
                        tooltip: 'Replace Image',
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        onPressed: () => _deleteImage(img.id, img.url),
                        tooltip: 'Delete Image',
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading images: $err')),
    );
  }

  Widget _buildImagePickerBox() {
    return GestureDetector(
      onTap: () => _pickImage(),
      child: Container(
        height: 250,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: _selectedImageBytes != null
            ? ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.memory(_selectedImageBytes!, fit: BoxFit.cover))
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_photo_alternate_outlined, size: 64, color: Color(0xFF6C3EF4)),
                  const SizedBox(height: 16),
                  Text('Tap to select a 4K image', style: TextStyle(color: Colors.grey[400])),
                ],
              ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF6C3EF4)),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildCategoryDropdown({required String value, required Function(String?) onChanged}) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        labelText: 'Category',
        prefixIcon: const Icon(Icons.category_outlined, color: Color(0xFF6C3EF4)),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildActionButton(String label, VoidCallback onPressed, {bool isLoading = false}) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF6C3EF4),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        shadowColor: const Color(0xFF6C3EF4).withValues(alpha: 0.4),
      ),
      child: isLoading
          ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
          : Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
    );
  }
}
