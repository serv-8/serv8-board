// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The operations board shell.
///
/// A single board by design: availability, capacity, breach risk and DR belong
/// on one screen because the questions are asked together ("is the SLA at
/// risk, and is there headroom to fix it?"). Splitting them into tabs would
/// make an operator click through the answer to one question.
library;

import 'package:flutter/material.dart';

import 'app_context.dart';
import 'screens/board_page.dart';
import 'theme.dart';

class BoardShell extends StatelessWidget {
  const BoardShell({super.key});

  @override
  Widget build(BuildContext context) {
    final ctx = BoardScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: serv8Accent,
                borderRadius: BorderRadius.circular(7),
              ),
              alignment: Alignment.center,
              child: const Text('S8',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 11)),
            ),
            const SizedBox(width: Sentin8Spacing.sm),
            const Text('Serv8:Board'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Sentin8Spacing.sm),
            child: Center(
              child: Text(ctx.user?.email ?? '',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary)),
            ),
          ),
          TextButton.icon(
            onPressed: ctx.signOut,
            icon: const Icon(Icons.logout, size: 16),
            label: const Text('Sign out'),
          ),
        ],
      ),
      body: Container(
        color: Sentin8Colors.background,
        child: const SingleChildScrollView(
          padding: EdgeInsets.all(Sentin8Spacing.xl),
          child: BoardPage(),
        ),
      ),
    );
  }
}
