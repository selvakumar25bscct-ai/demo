/// Account roles offered during StraySpark registration.
enum UserRole {
  volunteer(
    'volunteer',
    'Community volunteer',
    'Join feeding visits and coordinate care with neighbors.',
  ),
  communityMember(
    'community_member',
    'Community member',
    'Discover feeding points and support care in your neighborhood.',
  );

  const UserRole(this.apiValue, this.label, this.description);

  final String apiValue;
  final String label;
  final String description;
}
