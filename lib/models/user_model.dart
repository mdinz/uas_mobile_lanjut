class UserModel {
  const UserModel({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.image,
    required this.role,
  });

  final int id;
  final String username;
  final String firstName;
  final String lastName;
  final String email;
  final String image;
  final String role;

  bool get isAdmin => role.toLowerCase() == 'admin';

  String get fullName {
    final combined = '$firstName $lastName'.trim();
    if (combined.isNotEmpty) return combined;
    if (username.isNotEmpty) return username;
    return 'User';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'image': image,
        'role': role,
      };

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! num) {
      throw const FormatException('Data user tidak memiliki id yang valid.');
    }

    return UserModel(
      id: id.toInt(),
      username: _requiredString(json, 'username'),
      firstName: _requiredString(json, 'firstName'),
      lastName: _requiredString(json, 'lastName'),
      email: _requiredString(json, 'email'),
      image: _requiredString(json, 'image'),
      role: _requiredString(json, 'role'),
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) return value;
    throw FormatException('Data user tidak memiliki $key yang valid.');
  }
}
