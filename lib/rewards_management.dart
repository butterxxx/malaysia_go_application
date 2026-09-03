import 'package:flutter/material.dart';

import 'crud.dart';
import 'generic_crud.dart';

class XpRulesManagementPage extends StatelessWidget {
  const XpRulesManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const GenericCrudPage(
      title: 'Manage XP rules',
      tableName: 'xp_rules',
      fields: [
        CrudFieldConfig(key: 'activity_name', label: 'Activity name'),
        CrudFieldConfig(
          key: 'xp_value',
          label: 'XP value',
          type: CrudFieldType.number,
        ),
      ],
    );
  }
}

class BadgesManagementPage extends StatelessWidget {
  const BadgesManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const GenericCrudPage(
      title: 'Manage badges',
      tableName: 'badges',
      fields: [
        CrudFieldConfig(key: 'name', label: 'Badge name'),
        CrudFieldConfig(
          key: 'description',
          label: 'Description',
          type: CrudFieldType.longText,
          required: false,
        ),
        CrudFieldConfig(
          key: 'icon_name',
          label: 'Icon name (e.g. medal, star)',
          required: false,
        ),
      ],
    );
  }
}

class AchievementsManagementPage extends StatelessWidget {
  const AchievementsManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const GenericCrudPage(
      title: 'Manage achievements',
      tableName: 'achievements',
      fields: [
        CrudFieldConfig(key: 'title', label: 'Title'),
        CrudFieldConfig(
          key: 'description',
          label: 'Description',
          type: CrudFieldType.longText,
          required: false,
        ),
        CrudFieldConfig(
          key: 'milestone',
          label: 'Unlock condition',
          required: false,
        ),
        CrudFieldConfig(
          key: 'reward_xp',
          label: 'Reward XP',
          type: CrudFieldType.number,
        ),
      ],
    );
  }
}

class VouchersManagementPage extends StatelessWidget {
  const VouchersManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const GenericCrudPage(
      title: 'Manage vouchers',
      tableName: 'vouchers',
      fields: [
        CrudFieldConfig(key: 'business_name', label: 'Business name'),
        CrudFieldConfig(key: 'title', label: 'Voucher title'),
        CrudFieldConfig(
          key: 'description',
          label: 'Description',
          type: CrudFieldType.longText,
          required: false,
        ),
        CrudFieldConfig(
          key: 'discount_percent',
          label: 'Discount %',
          type: CrudFieldType.number,
        ),
        CrudFieldConfig(key: 'code', label: 'Voucher code'),
        CrudFieldConfig(
          key: 'expiry_date',
          label: 'Expiry date',
          type: CrudFieldType.date,
          required: false,
        ),
        CrudFieldConfig(
          key: 'is_active',
          label: 'Active',
          type: CrudFieldType.boolean,
          required: false,
          showInList: false,
        ),
      ],
    );
  }
}