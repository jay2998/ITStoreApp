/// Temporary presentation switches for backend data that is known to be
/// wrong or inconsistent.
///
/// These flags only hide or show existing UI. They never change the data, the
/// API calls, the models or any value the app sends or displays. Each flag can
/// be flipped independently once the corresponding backend data is corrected.
library;

/// Shows the "Featured:" pill on the home hero, prefixed with the product
/// title.
///
/// The hero copy is CMS-driven and the featured product comes from the products
/// feed, so the two can contradict each other.
const bool showFeaturedPill =
    false; // set to true once backend data is corrected

/// Shows the category caption on product cards and on the product detail page.
///
/// `category_name` is not normalised between endpoints, so the same product can
/// surface different category strings in different places.
const bool showProductCategoryLabel =
    false; // set to true once backend data is corrected
