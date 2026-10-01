// Domain model for the contact form (PACK NEXT). Mirrors the quote flow:
// the visitor reaches the company without walking the Bag Builder wizard.

/// One contact-form submission. Validation mirrors the quote's client
/// rules — name present, reachable email, usable phone (see ContactState).
class ContactMessage {
  final String name;
  final String email;
  final String phone;
  final String message;
  const ContactMessage({
    this.name = '',
    this.email = '',
    this.phone = '',
    this.message = '',
  });

  ContactMessage copyWith({
    String? name,
    String? email,
    String? phone,
    String? message,
  }) =>
      ContactMessage(
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        message: message ?? this.message,
      );
}
