import 'package:flutter/material.dart';

import '../../models/employee_model.dart';
import '../../theme/app_theme.dart';

class ProfileView extends StatefulWidget {
  final EmployeeModel user;

  const ProfileView({super.key, required this.user});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  @override
  Widget build(BuildContext context) {
    final user = widget.user;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _profileHeader(user),
            const SizedBox(height: 28),
            _detailsSection(user),
            const SizedBox(height: 24),
            _statsCards(),
          ],
        ),
      ),
    );
  }

  Widget _profileHeader(EmployeeModel user) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.slate900,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                user.initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${user.employeeCode} · ${user.roleName}',
                  style: const TextStyle(fontSize: 13, color: AppColors.slate600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailsSection(EmployeeModel user) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'EMPLOYEE DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: AppColors.slate500,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.slate50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.slate200),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 400;
                final items = [
                  _detailItem('Department', 'Executive Office'),
                  _detailItem('Reporting Manager', 'None'),
                  _detailItem('Work Email', user.email),
                  _detailItem('Mobile Number', '+91 98765 43210'),
                  _detailItem('Joining Date', '2024-01-15'),
                  _detailItemWidget('Employment Status', _statusBadge('Active')),
                ];
                if (isWide) {
                  return Wrap(
                    spacing: 24,
                    runSpacing: 16,
                    children: items.map((item) {
                      return SizedBox(width: (constraints.maxWidth - 48) / 2, child: item);
                    }).toList(),
                  );
                }
                return Column(
                  children: items.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: item,
                  )).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.slate500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.slate900,
          ),
        ),
      ],
    );
  }

  Widget _detailItemWidget(String label, Widget value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.slate500),
        ),
        const SizedBox(height: 4),
        value,
      ],
    );
  }

  Widget _statusBadge(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.emerald50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.emerald700,
        ),
      ),
    );
  }

  Widget _statsCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;
        final cards = [
          _statCard('Assigned Tasks', '18', [
            ('Completed', '12', AppColors.emerald700),
            ('Active / Pending', '6', AppColors.blue700),
          ]),
          _statCard('R&R Responsibilities', '4', [
            ('Active Checklists', '3', AppColors.slate800),
            ('Completed Checklists', '1', AppColors.emerald700),
          ]),
          _statCard('Attendance Summary', '21 days', [
            ('Total Logged', '24 records', AppColors.slate800),
            ('Status Today', 'Present', AppColors.emerald700),
          ]),
        ];

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: cards.map((card) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: card,
                ),
              );
            }).toList(),
          );
        }
        return Column(
          children: cards.map((card) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: card,
          )).toList(),
        );
      },
    );
  }

  Widget _statCard(String title, String mainValue, List<(String, String, Color)> subs) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.slate500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            mainValue,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.slate900,
            ),
          ),
          const SizedBox(height: 10),
          ...subs.map((sub) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Text(
                  '${sub.$1}: ',
                  style: const TextStyle(fontSize: 12, color: AppColors.slate600),
                ),
                Text(
                  sub.$2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: sub.$3,
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }
}
