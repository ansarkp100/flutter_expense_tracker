
from django.core.management.base import BaseCommand
from expenses.models import Category

DEFAULT_CATEGORIES = [
    ("Food", "expense", "restaurant"),
    ("Transport", "expense", "directions_car"),
    ("Shopping", "expense", "shopping_bag"),
    ("Bills", "expense", "receipt"),
    ("Health", "expense", "medical_services"),
    ("Education", "expense", "school"),
    ("Entertainment", "expense", "movie"),
    ("Salary", "income", "payments"),
    ("Freelance", "income", "work"),
    ("Investment", "income", "trending_up"),
    ("Other", "expense", "category"),
]

class Command(BaseCommand):
    help = "Create default transaction categories"

    def handle(self, *args, **options):
        created_count = 0

        for name, category_type, icon in DEFAULT_CATEGORIES:
            category, created = Category.objects.get_or_create(
                user=None,
                name=name,
                category_type=category_type,
                defaults={
                    "icon": icon,
                    "is_default": True,
                },
            )

            if created:
                created_count += 1

        self.stdout.write(
            self.style.SUCCESS(
                f"Default categories ready. Created: {created_count}"
            )
        )