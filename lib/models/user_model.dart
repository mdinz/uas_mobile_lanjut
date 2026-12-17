class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.isActive,
    required this.avatarUrl,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final bool isActive;
  final String? avatarUrl;

  bool get isAdmin => role.toLowerCase() == 'admin';

  String get fullName => name;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'phone': phone,
    'role': role,
    'is_active': isActive,
    'avatar_url': avatarUrl,
  };

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final isActive = json['is_active'];
    if (id is! num) {
      throw const FormatException('Data user tidak memiliki id yang valid.');
    }
    if (isActive is! bool) {
      throw const FormatException(
        'Data user tidak memiliki is_active yang valid.',
      );
    }

    return UserModel(
      id: id.toInt(),
      name: _requiredString(json, 'name'),
      email: _requiredString(json, 'email'),
      phone: _optionalString(json, 'phone'),
      role: _requiredString(json, 'role'),
      isActive: isActive,
      avatarUrl: _optionalString(json, 'avatar_url'),
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) return value;
    throw FormatException('Data user tidak memiliki $key yang valid.');
  }

  static String? _optionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null || value is String) return value as String?;
    throw FormatException('Data user memiliki $key yang tidak valid.');
  }
}
