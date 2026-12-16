import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';
import '../services/auth_service.dart';
import '../services/task_service.dart';
import '../theme/app_theme.dart';
import '../widgets/task_stats_row.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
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
        final response = await http
            .get(
              Uri.parse(_authMeUrl),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          await prefs.setString(_profileCacheKey, jsonEncode(data));
          if (!mounted) return;
          _applyProfileData(
            data,
            tasks: _tasksForUser(data, tasks),
            fromCache: false,
          );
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

  Future<bool> _loadFromCache(SharedPreferences prefs, List<Task> tasks) async {
    final rawCache = prefs.getString(_profileCacheKey);
    if (rawCache != null && rawCache.isNotEmpty) {
      try {
        final data = jsonDecode(rawCache) as Map<String, dynamic>;
        if (!mounted) return true;
        _applyProfileData(
          data,
          tasks: _tasksForUser(data, tasks),
          fromCache: true,
        );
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
        _fullName = (cachedName != null && cachedName.trim().isNotEmpty)
            ? cachedName.trim()
            : 'User';
        _username = '-';
        _email = (cachedEmail != null && cachedEmail.trim().isNotEmpty)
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

  List<Task> _tasksForUser(Map<String, dynamic> profile, List<Task> tasks) {
    final userId = (profile['id'] as num?)?.toInt();
    final isAdmin = (profile['role'] as String?)?.toLowerCase() == 'admin';
    if (isAdmin) return tasks;
    if (userId == null) return [];
    return tasks.where((task) => task.userId == userId).toList();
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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Keluar dari akun?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: const Text(
          'Kamu harus login lagi untuk membuka task.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Keluar',
              style: TextStyle(
                color: AppTheme.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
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
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.navy),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: RefreshIndicator(
                    onRefresh: _init,
                    color: AppTheme.navy,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      children: [
                        if (_usingCache) _buildCacheNotice(),
                        _buildUserCard(),
                        const SizedBox(height: 12),
                        TaskStatsRow(
                          total: total,
                          active: active,
                          done: done,
                          overdue: overdue,
                        ),
                        const SizedBox(height: 12),
                        _buildProgressCard(progress, done, total),
                        const SizedBox(height: 22),
                        const Text(
                          'Informasi Akun',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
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
                        _buildInfoTile(Icons.email_outlined, 'Email', _email),
                        _buildInfoTile(
                          Icons.verified_user_outlined,
                          'Role',
                          _role,
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 48,
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout_rounded, size: 19),
                            label: const Text('Keluar'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.danger,
                              side: const BorderSide(color: AppTheme.danger),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Center(
                          child: Text(
                            'TaskMate - Your Academic Task Partner',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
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
        color: AppTheme.softSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: AppTheme.warning),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Menampilkan data profil dari cache lokal.',
              style: TextStyle(fontSize: 12, color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    final initial = _fullName.isEmpty ? '?' : _fullName[0].toUpperCase();

    if (_imageUrl.isEmpty) {
      return Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          color: AppTheme.navy,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: AppTheme.softSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Image.network(
          _imageUrl,
          width: 84,
          height: 84,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            width: 84,
            height: 84,
            color: AppTheme.navy,
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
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
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          _buildAvatar(),
          const SizedBox(height: 14),
          Text(
            _fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (_username != '-') ...[
            const SizedBox(height: 2),
            Text(
              '@$_username',
              style: const TextStyle(
                color: AppTheme.navy,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            _email,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: _isAdmin ? AppTheme.navy : AppTheme.tealSlate,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _role,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressCard(double progress, int done, int total) {
    final pct = (progress * 100).round();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Pencapaian Tugas',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                total == 0 ? '0%' : '$pct%',
                style: const TextStyle(
                  color: AppTheme.navy,
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            total == 0 ? 'Belum ada task' : '$done dari $total task selesai',
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppTheme.softSurface,
              valueColor: const AlwaysStoppedAnimation(AppTheme.navy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: AppTheme.cardDecoration,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.softSurface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppTheme.navy, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
