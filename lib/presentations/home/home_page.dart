import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:kyounime/widgets/skeleton.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  skeleton(
                    width: 140,
                    height: 32,
                    rounded: 8,
                    color: colors.primary,
                  ),
                  skeleton(
                    width: 32,
                    height: 32,
                    rounded: 8,
                    color: colors.primary,
                  ),
                ],
              ),
            ),
            Container(
              height: 240,
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: skeleton(rounded: 8, color: colors.primary),
            ),

            // e.g. section 1
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 9,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      skeleton(
                        width: 120,
                        height: 32,
                        rounded: 8,
                        color: colors.primary,
                      ),
                      skeleton(
                        width: 32,
                        height: 32,
                        rounded: 8,
                        color: colors.primary,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    separatorBuilder: (context, index) => Gap(9),
                    itemBuilder: (context, index) => skeleton(
                      width: 86,
                      height: 32,
                      rounded: 8,
                      color: colors.primary,
                    ),
                    itemCount: 6,
                  ),
                ),
                SizedBox(
                  height: 182 + 9 + 28,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    separatorBuilder: (context, index) => Gap(9),
                    itemBuilder: (context, index) => Column(
                      spacing: 9,
                      children: [
                        skeleton(
                          width: 140,
                          height: 182,
                          rounded: 8,
                          color: colors.primary,
                        ),
                        skeleton(
                          width: 140,
                          height: 28,
                          rounded: 8,
                          color: colors.primary,
                        ),
                      ],
                    ),
                    itemCount: 8,
                  ),
                ),
              ],
            ),

            // e.g. section 2
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 9,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      skeleton(
                        width: 120,
                        height: 32,
                        rounded: 8,
                        color: colors.primary,
                      ),
                      skeleton(
                        width: 32,
                        height: 32,
                        rounded: 8,
                        color: colors.primary,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    separatorBuilder: (context, index) => Gap(9),
                    itemBuilder: (context, index) => skeleton(
                      width: 86,
                      height: 32,
                      rounded: 8,
                      color: colors.primary,
                    ),
                    itemCount: 6,
                  ),
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 9,
                    mainAxisSpacing: 9,
                    childAspectRatio: 140 / 219,
                  ),
                  itemCount: 20,
                  itemBuilder: (context, index) {
                    return Column(
                      children: [
                        Expanded(
                          child: skeleton(rounded: 8, color: colors.primary),
                        ),
                        const Gap(9),
                        skeleton(height: 28, rounded: 8, color: colors.primary),
                      ],
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
