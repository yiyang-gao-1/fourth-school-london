// Two-sided conditional permutation counts for three nested neighbourhoods.
// The original run used std::mt19937 with libc++ uniform_int_distribution.
// Explicit low-bit rejection sampling preserves its integer draws when the
// default distribution in another C++ standard library would differ.
#include <cmath>
#include <cstdio>
#include <random>
#include <vector>

int main() {
    int n, draws;
    if (std::scanf("%d%d", &n, &draws) != 2 || n != 4993 || draws != 49999) return 1;
    std::vector<double> a(n), b(n);
    double sa = 0, sb = 0;
    for (int i = 0; i < n; ++i) {
        if (std::scanf("%lf%lf", &a[i], &b[i]) != 2) return 1;
        sa += a[i];
        sb += b[i];
    }
    std::mt19937 generator(20250916);
    // 2^13 is the smallest power of two covering the 4,993 areas.
    const unsigned mask = (1u << 13) - 1;
    std::vector<int> seen(n, -1);
    int sample_id = 0;
    for (int i = 0; i < n; ++i) {
        double ax = 0, bx = 0, observed_a[3], observed_b[3];
        int count_a[3] = {}, count_b[3] = {};
        for (int j = 0; j < 12; ++j) {
            int k;
            if (std::scanf("%d", &k) != 1 || k < 1 || k > n || k == i + 1) return 2;
            ax += a[k - 1];
            bx += b[k - 1];
            if (j % 4 == 3) {
                observed_a[j / 4] = ax;
                observed_b[j / 4] = bx;
            }
        }
        for (int h = 0; h < draws; ++h) {
            // Keep the focal observation fixed and sample without replacement.
            seen[i] = ++sample_id;
            ax = bx = 0;
            for (int j = 0; j < 12; ++j) {
                int k;
                do { k = static_cast<int>(generator() & mask); }
                while (k >= n || seen[k] == sample_id);
                seen[k] = sample_id;
                ax += a[k];
                bx += b[k];
                if (j % 4 != 3) continue;
                const int band = j / 4;
                const double ma = (sa - a[i]) * (j + 1) / (n - 1);
                const double mb = (sb - b[i]) * (j + 1) / (n - 1);
                count_a[band] += std::abs(ax - ma) + 1e-9 >= std::abs(observed_a[band] - ma);
                count_b[band] += std::abs(bx - mb) + 1e-9 >= std::abs(observed_b[band] - mb);
            }
        }
        for (int h = 0; h < 3; ++h)
            std::printf("%d %d %d %d\n", i + 1, (h + 1) * 4, count_a[h], count_b[h]);
    }
}

