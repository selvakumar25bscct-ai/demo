/// Interfaces available in the role-based dashboard navigation.
enum DashboardRole {
  administrator('Administrator', 'Manage community animal-care activities.'),
  volunteer('Volunteer', 'Coordinate your feeding and care activities.'),
  communityMember('Community Member', 'Discover ways to support nearby care.');

  const DashboardRole(this.label, this.description);

  final String label;
  final String description;
}
