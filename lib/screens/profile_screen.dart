import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';
import '../services/auth_service.dart';
import '../services/task_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color _primary = Color(0xFF6558D3);
  static const Color _dark = Color(0xFF292640);
  static const Color _grey = Color(0xFF858198);

  static const String _tokenKey = 'access_token';
  static const String _profileCacheKey = 'cached_user_profile';
  static const String _authMeUrl = 'https://dummyjson.com/auth/me';

  String _fullName = 'User';
  String _username = '-';
  String _email = '-';
  String _role = 'USER';
  String _imageUrl = '';
  List<Task> _tasks = [];
  bool _loading = true;
  bool _usingCache = false;

  bool get _isAdmin => _role.toUpperCase() == 'ADMIN';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (mounted) {
      setState(() => _loading = true);
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final tasks = await TaskService.loadTasks();

    if (token != null && token.isNotEmpty) {
      try {
        final response = await http.get(
          Uri.parse(_authMeUrl),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          await prefs.setString(_profileCacheKey, jsonEncode(data));
          if (!mounted) return;
          _applyProfileData(data, tasks: tasks, fromCache: false);
          return;
        }

        if (response.statusCode == 401 || response.statusCode == 403) {
          await prefs.remove(_tokenKey);
          await prefs.remove(_profileCacheKey);
          await _redirectToLogin('Sesi berakhir, silakan login kembali.');
          return;
        }
      } catch (_) {
        // Gagal memanggil API (mis. offline/timeout), lanjut ke fallback cache.
      }
    }

    final loadedFromCache = await _loadFromCache(prefs, tasks);
    if (!loadedFromCache) {
      await _redirectToLogin('Silakan login untuk melihat profil.');
    }
  }

  Future<bool> _loadFromCache(
    SharedPreferences prefs,
    List<Task> tasks,
  ) async {
    final rawCache = prefs.getString(_profileCacheKey);
    if (rawCache != null && rawCache.isNotEmpty) {
      try {
        final data = jsonDecode(rawCache) as Map<String, dynamic>;
        if (!mounted) return true;
        _applyProfileData(data, tasks: tasks, fromCache: true);
        return true;
      } catch (_) {
        // Abaikan cache yang rusak.
      }
    }

    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final cachedName = await AuthService.getUserName();
    final cachedEmail = await AuthService.getUserEmail();

    if (isLoggedIn ||
        (cachedName != null && cachedName.trim().isNotEmpty) ||
        (cachedEmail != null && cachedEmail.trim().isNotEmpty)) {
      if (!mounted) return true;
      setState(() {
        _fullName =
            (cachedName != null && cachedName.trim().isNotEmpty)
                ? cachedName.trim()
                : 'User';
        _username = '-';
        _email =
            (cachedEmail != null && cachedEmail.trim().isNotEmpty)
                ? cachedEmail.trim()
                : '-';
        _role = 'USER';
        _imageUrl = '';
        _tasks = tasks;
        _usingCache = true;
        _loading = false;
      });
      return true;
    }

    return false;
  }

  void _applyProfileData(
    Map<String, dynamic> data, {
    required List<Task> tasks,
    required bool fromCache,
  }) {
    final first = (data['firstName'] as String? ?? '').trim();
    final last = (data['lastName'] as String? ?? '').trim();
    final combinedName = '$first $last'.trim();
    final username = (data['username'] as String? ?? '').trim();
    final email = (data['email'] as String? ?? '').trim();
    final rawRole = (data['role'] as String? ?? 'user').trim().toUpperCase();
    final image = (data['image'] as String? ?? '').trim();

    setState(() {
      _fullName = combinedName.isNotEmpty
          ? combinedName
          : (username.isNotEmpty ? username : 'User');
      _username = username.isNotEmpty ? username : '-';
      _email = email.isNotEmpty ? email : '-';
      _role = rawRole == 'ADMIN' ? 'ADMIN' : 'USER';
      _imageUrl = image;
      _tasks = tasks;
      _usingCache = fromCache;
      _loading = false;
    });
  }

  Future<void> _redirectToLogin(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu harus login lagi untuk membuka task.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_profileCacheKey);
    await AuthService.logout();

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final total = _tasks.length;
    final done = _tasks.where((t) => t.isDone).length;
    final active = total - done;
    final overdue = _tasks.where((t) => t.isOverdue).length;
    final progress = total == 0 ? 0.0 : done / total;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _dark,
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _init,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _primary))
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: RefreshIndicator(
                    onRefresh: _init,
                    color: _primary,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                      children: [
                        if (_usingCache) _buildCacheNotice(),
                        _buildUserCard(),
                        const SizedBox(height: 16),
                        _buildStats(total, active, done, overdue),
                        const SizedBox(height: 16),
                        _buildProgressCard(progress, done, total),
                        const SizedBox(height: 24),
                        const Text(
                          'Informasi Akun',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _dark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildInfoTile(
                          Icons.person_outline,
                          'Nama Lengkap',
                          _fullName,
                        ),
                        _buildInfoTile(
                          Icons.alternate_email_rounded,
                          'Username',
                          _username == '-' ? '-' : '@$_username',
                        ),
                        _buildInfoTile(
                          Icons.email_outlined,
                          'Email',
                          _email,
                        ),
                        _buildInfoTile(
                          Icons.verified_user_outlined,
                          'Role',
                          _role,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text(
                              'Keluar',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Center(
                          child: Text(
                            'TaskMate - Your Academic Task Partner',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF9995AA),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildCacheNotice() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: Colors.amber.shade900),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Menampilkan data profil dari cache lokal.',
              style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    final initial = _fullName.isEmpty ? '?' : _fullName[0].toUpperCase();

    if (_imageUrl.isEmpty) {
      return CircleAvatar(
        radius: 44,
        backgroundColor: _primary,
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 36,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: 44,
      backgroundColor: _primary.withValues(alpha: 0.12),
      child: ClipOval(
        child: Image.network(
          _imageUrl,
          width: 88,
          height: 88,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            width: 88,
            height: 88,
            color: _primary,
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 36,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUserCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          _buildAvatar(),
          const SizedBox(height: 14),
          Text(
            _fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _dark,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (_username != '-') ...[
            const SizedBox(height: 4),
            Text(
              '@$_username',
              style: const TextStyle(
                color: _primary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(_email, style: const TextStyle(color: _grey, fontSize: 14)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: _isAdmin
                  ? _primary.withValues(alpha: 0.14)
                  : Colors.teal.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _role,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: _isAdmin ? _primary : Colors.teal.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStats(int total, int active, int done, int overdue) {
    Widget stat(String label, int value, IconData icon, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 6),
              Text(
                '$value',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _dark,
                ),
              ),
              Text(label, style: const TextStyle(fontSize: 11, color: _grey)),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        stat('Total', total, Icons.list_alt_rounded, _primary),
        const SizedBox(width: 10),
        stat('Aktif', active, Icons.pending_actions_rounded, Colors.orange),
        const SizedBox(width: 10),
        stat('Selesai', done, Icons.check_circle_rounded, Colors.green),
        const SizedBox(width: 10),
        stat('Telat', overdue, Icons.warning_amber_rounded, Colors.red),
      ],
    );
  }

  Widget _buildProgressCard(double progress, int done, int total) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pencapaian',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Text(
            total == 0
                ? 'Belum ada task'
                : '${(progress * 100).round()}% task selesai',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$done dari $total task',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Icon(icon, color: _grey),
        title: Text(label, style: const TextStyle(fontSize: 12, color: _grey)),
        subtitle: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _dark,
          ),
        ),
      ),
    );
  }
}
