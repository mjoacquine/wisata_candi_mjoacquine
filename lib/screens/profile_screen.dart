import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:wisata_candi_joacquine/data/candi_data.dart';
import 'package:wisata_candi_joacquine/models/candi.dart';
import 'package:wisata_candi_joacquine/providers/favorite_provider.dart';
import 'package:wisata_candi_joacquine/providers/auth_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const String _profileImageKey = 'profile_image_path';

  String _fullName = '';
  String _username = '';
  bool _isSignedInPrefs = false;
  int _favoriteCandiCountPrefs = 0;

  String _imageFile = '';
  Uint8List? _webImageBytes;
  final picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadAndDecryptUserData();
    _loadProfileImage();
  }

  Future<void> _loadProfileImage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPath = prefs.getString(_profileImageKey) ?? '';
    if (!mounted) return;
    setState(() {
      _imageFile = savedPath;
    });
  }

  Future<void> _getImage(ImageSource source) async {
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileImageKey, pickedFile.path);

      if (kIsWeb) {
        final Uint8List bytes = await pickedFile.readAsBytes();
        if (!mounted) return;
        setState(() {
          _imageFile = pickedFile.path;
          _webImageBytes = bytes;
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _imageFile = pickedFile.path;
      });
    }
  }

  void _showPicker() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Image Source',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.of(context).pop();
                _getImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Camera'),
              onTap: () {
                Navigator.of(context).pop();
                _getImage(ImageSource.camera);
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _loadAndDecryptUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final isSignedIn = prefs.getBool('isSignedIn') ?? false;
    final encryptedFullName =
        prefs.getString('fullname') ?? prefs.getString('fulname') ?? '';
    final encryptedUsername = prefs.getString('username') ?? '';
    final keyString = prefs.getString('key') ?? '';
    final ivString = prefs.getString('iv') ?? '';

    String decryptedName = '';
    String decryptedUsername = '';

    if (isSignedIn &&
        keyString.isNotEmpty &&
        ivString.isNotEmpty &&
        (encryptedFullName.isNotEmpty || encryptedUsername.isNotEmpty)) {
      try {
        final key = encrypt.Key.fromBase64(keyString);
        final iv = encrypt.IV.fromBase64(ivString);
        final encrypter = encrypt.Encrypter(encrypt.AES(key));

        if (encryptedFullName.isNotEmpty) {
          decryptedName = encrypter.decrypt64(encryptedFullName, iv: iv);
        }
        if (encryptedUsername.isNotEmpty) {
          decryptedUsername = encrypter.decrypt64(encryptedUsername, iv: iv);
        }
      } catch (e) {
        debugPrint('Error decrypting profile data: $e');
        decryptedName = '';
        decryptedUsername = '';
      }
    }

    int favCount = 0;
    for (final Candi candi in candiList) {
      final bool isFav = prefs.getBool('favorite_${candi.name}') ?? false;
      if (isFav) {
        favCount++;
      }
    }

    if (!mounted) return;
    setState(() {
      _isSignedInPrefs = isSignedIn;
      _fullName = decryptedName;
      _username = decryptedUsername;
      _favoriteCandiCountPrefs = favCount;
    });
  }

  Future<void> editFullName(String newName) async {
    if (newName.trim().isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final keyString = prefs.getString('key') ?? '';
    final ivString = prefs.getString('iv') ?? '';

    encrypt.Key key;
    encrypt.IV iv;

    if (keyString.isNotEmpty && ivString.isNotEmpty) {
      key = encrypt.Key.fromBase64(keyString);
      iv = encrypt.IV.fromBase64(ivString);
    } else {
      key = encrypt.Key.fromLength(32);
      iv = encrypt.IV.fromLength(16);
      await prefs.setString('key', key.base64);
      await prefs.setString('iv', iv.base64);
    }

    final encrypter = encrypt.Encrypter(encrypt.AES(key));
    final encryptedNewName = encrypter.encrypt(newName.trim(), iv: iv).base64;

    await prefs.setString('fullname', encryptedNewName);
    await prefs.setString('fulname', encryptedNewName);

    if (!mounted) return;
    setState(() {
      _fullName = newName.trim();
    });
  }

  Future<void> _showEditFullNameDialog() async {
    final controller = TextEditingController(text: _fullName);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit Nama'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Nama Lengkap',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final updatedName = controller.text;
                Navigator.pop(dialogContext);
                await editFullName(updatedName);
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
    controller.dispose();
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isSignedIn', false);
    await prefs.setString('name', '');
    await prefs.setString('fullname', '');
    await prefs.setString('fulname', '');
    await prefs.setString('username', '');
    await prefs.setString('password', '');
    await prefs.setString(_profileImageKey, '');

    if (!mounted) return;
    context.read<AuthProvider>().signOut();
    setState(() {
      _isSignedInPrefs = false;
      _fullName = '';
      _username = '';
      _imageFile = '';
      _webImageBytes = null;
    });
  }

  void signIn() {
    Navigator.pushNamed(context, '/signin').then((_) {
      _loadAndDecryptUserData();
      _loadProfileImage();
    });
  }

  @override
  Widget build(BuildContext context) {
    final providerFavCount = context.watch<FavoriteProvider>().count;
    final favoriteCount =
        providerFavCount > 0 ? providerFavCount : _favoriteCandiCountPrefs;

    // Mengambil status dan data dari AuthProvider
    final auth = context.watch<AuthProvider>();
    final bool isSignedIn = auth.isSignedIn || _isSignedInPrefs;
    final String displayUsername =
        _username.isNotEmpty ? _username : auth.username;
    final String displayFullName = _fullName;

    final bool hasValidFile =
        !kIsWeb && _imageFile.isNotEmpty && File(_imageFile).existsSync();

    return Scaffold(
      body: Stack(
        children: [
          // Latar belakang header warna ungu (Slide hal. 7)
          Container(
            height: 200,
            width: double.infinity,
            color: Colors.deepPurple,
          ),
          // Bungkus Column dengan Padding horizontal 16 (Slide hal. 9)
          SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                children: [
                  // TODO: 2. Buat ProfileHeader (foto profil & ikon kamera) (Slide hal. 11-12)
                  Padding(
                    padding: const EdgeInsets.only(top: 150),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              border:
                                  Border.all(color: Colors.deepPurple, width: 2),
                              shape: BoxShape.circle,
                            ),
                            child: ClipOval(
                              child: SizedBox(
                                width: 100,
                                height: 100,
                                child: kIsWeb && _webImageBytes != null
                                    ? Image.memory(
                                        _webImageBytes!,
                                        fit: BoxFit.cover,
                                      )
                                    : hasValidFile
                                        ? Image.file(
                                            File(_imageFile),
                                            fit: BoxFit.cover,
                                          )
                                        : Image.asset(
                                            'images/placeholder_image.png',
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) {
                                              return Container(
                                                color: Colors.deepPurple[100],
                                                child: const Icon(
                                                  Icons.person,
                                                  size: 50,
                                                  color: Colors.deepPurple,
                                                ),
                                              );
                                            },
                                          ),
                              ),
                            ),
                          ),
                          if (isSignedIn)
                            IconButton(
                              onPressed: _showPicker,
                              icon: Icon(
                                Icons.camera_alt,
                                color: Colors.deepPurple[50],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // TODO: 3. Buat ProfileInfo (Slide hal. 14-15)
                  // Baris 1: Pengguna (mengambil data dari AuthProvider)
                  Row(children: [
                    SizedBox(
                      width: MediaQuery.of(context).size.width / 3,
                      child: const Row(children: [
                        Icon(Icons.lock, color: Colors.amber),
                        SizedBox(width: 8),
                        Text('Pengguna',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                      ]),
                    ),
                    Expanded(
                      child: Text(': ${isSignedIn ? displayUsername : ''}',
                          style: const TextStyle(fontSize: 18)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Divider(color: Colors.deepPurple[100]),
                  const SizedBox(height: 4),

                  // Baris 2: Nama (Dilengkapi ikon edit jika signed in - Slide hal. 15)
                  Row(children: [
                    SizedBox(
                      width: MediaQuery.of(context).size.width / 3,
                      child: const Row(children: [
                        Icon(Icons.person, color: Colors.blue),
                        SizedBox(width: 8),
                        Text('Nama',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                      ]),
                    ),
                    Expanded(
                      child: Text(': ${isSignedIn ? displayFullName : ''}',
                          style: const TextStyle(fontSize: 18)),
                    ),
                    if (isSignedIn)
                      IconButton(
                        onPressed: _showEditFullNameDialog,
                        icon: const Icon(Icons.edit),
                      ),
                  ]),
                  const SizedBox(height: 4),
                  Divider(color: Colors.deepPurple[100]),
                  const SizedBox(height: 4),

                  // Baris 3: Favorit
                  Row(children: [
                    SizedBox(
                      width: MediaQuery.of(context).size.width / 3,
                      child: const Row(children: [
                        Icon(Icons.favorite, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Favorit',
                            style: TextStyle(
                                fontSize: 18, fontWeight:
