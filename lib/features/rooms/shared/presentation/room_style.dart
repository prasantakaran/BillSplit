import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../domain/money.dart';

String roomMoney(int paise) => CurrencyFormatter.format(Money.toRupees(paise));
const roomCaption = TextStyle(
  fontSize: 12.5,
  color: AppColors.lightTextSecondary,
);
const roomHeading = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
  color: AppColors.brandNavy,
);
