
from django.contrib.auth.models import User
from django.contrib.auth.password_validation import validate_password
from rest_framework import serializers
from .models import *


class RegisterSerializer(serializers.ModelSerializer):
    name = serializers.CharField(max_length=150)
    email = serializers.EmailField()
    password = serializers.CharField(
        write_only=True,
        min_length=8
    )
    password_confirm = serializers.CharField(
        write_only=True
    )

    class Meta:
        model = User
        fields = [
            'name',
            'email',
            'password',
            'password_confirm',
        ]

    def validate_email(self, value):
        value = value.strip().lower()

        if User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError(
                "An account with this email already exists."
            )

        return value

    def validate(self, attrs):
        if attrs['password'] != attrs['password_confirm']:
            raise serializers.ValidationError({
                'password_confirm': 'Passwords do not match.'
            })

        validate_password(attrs['password'])

        username = attrs['email'][:150]

        if User.objects.filter(username=username).exists():
            raise serializers.ValidationError({
                'email': 'This username is already registered.'
            })

        return attrs

    def create(self, validated_data):
        name = validated_data.pop('name')
        validated_data.pop('password_confirm')

        first_name, _, last_name = name.strip().partition(' ')

        user = User.objects.create_user(
            username=validated_data['email'][:150],
            email=validated_data['email'],
            password=validated_data['password'],
            first_name=first_name,
            last_name=last_name,
        )

        return user


class UserProfileSerializer(serializers.ModelSerializer):
    name = serializers.CharField(
        max_length=150,
        required=False,
        write_only=True
    )

    class Meta:
        model = User
        fields = [
            'id',
            'name',
            'email',
        ]
        read_only_fields = ['id']

    def to_representation(self, instance):
        data = super().to_representation(instance)
        data['name'] = instance.get_full_name() or instance.username
        return data

    def validate_email(self, value):
        value = value.strip().lower()
        user = self.instance

        if User.objects.filter(
            email__iexact=value
        ).exclude(pk=user.pk).exists():
            raise serializers.ValidationError(
                'This email is already registered.'
            )

        new_username = value[:150]

        if User.objects.filter(
            username=new_username
        ).exclude(pk=user.pk).exists():
            raise serializers.ValidationError(
                'This email cannot be used as the username.'
            )

        return value

    def update(self, instance, validated_data):
        name = validated_data.pop('name', None)
        email = validated_data.get('email')

        if name is not None:
            first_name, _, last_name = name.strip().partition(' ')
            instance.first_name = first_name
            instance.last_name = last_name

        if email:
            instance.email = email
            instance.username = email[:150]

        instance.save()
        return instance


class CategorySerializer(serializers.ModelSerializer):

    class Meta:
        model = Category
        fields = [
            'id',
            'name',
            'category_type',
            'icon',
            'is_default',
        ]
        read_only_fields = ['id', 'is_default']

    def validate_name(self, value):
        return value.strip()

    def create(self, validated_data):
        user = self.context['request'].user

        return Category.objects.create(
            user=user,
            **validated_data
        )


class TransactionSerializer(serializers.ModelSerializer):

    category_name = serializers.CharField(
        source='category.name',
        read_only=True
    )

    class Meta:
        model = Transaction
        fields = [
            'id',
            'transaction_type',
            'category',
            'category_name',
            'amount',
            'description',
            'transaction_date',
            'created_at',
            'updated_at',
        ]

        read_only_fields = [
            'id',
            'created_at',
            'updated_at',
        ]

    def validate_amount(self, value):
        if value <= 0:
            raise serializers.ValidationError(
                'Amount must be greater than zero.'
            )

        return value

    def validate(self, attrs):
        category = attrs.get(
            'category',
            getattr(self.instance, 'category', None)
        )

        transaction_type = attrs.get(
            'transaction_type',
            getattr(self.instance, 'transaction_type', None)
        )

        if category and transaction_type:
            user = self.context['request'].user

            if category.user_id not in (None, user.id):
                raise serializers.ValidationError({
                    'category': 'You cannot use another user category.'
                })

            if category.category_type != transaction_type:
                raise serializers.ValidationError({
                    'category': 'Category type must match transaction type.'
                })

        return attrs

    def create(self, validated_data):
        return Transaction.objects.create(
            user=self.context['request'].user,
            **validated_data
        )


class UserFinancialSettingsSerializer(serializers.ModelSerializer):

    class Meta:
        model = UserFinancialSettings
        fields = [
            'opening_balance',
            'opening_balance_set',
            'updated_at',
        ]
        read_only_fields = [
            'opening_balance_set',
            'updated_at',
        ]

    def validate_opening_balance(self, value):
        if value < 0:
            raise serializers.ValidationError(
                'Opening balance cannot be negative.'
            )

        return value

    def update(self, instance, validated_data):
        instance.opening_balance = validated_data.get(
            'opening_balance',
            instance.opening_balance,
        )
        instance.opening_balance_set = True
        instance.save()

        return instance


class ChangePasswordSerializer(serializers.Serializer):
    current_password = serializers.CharField(
        write_only=True,
        required=True
    )
    new_password = serializers.CharField(
        write_only=True,
        required=True,
        min_length=8
    )
    confirm_password = serializers.CharField(
        write_only=True,
        required=True
    )

    def validate_current_password(self, value):
        user = self.context['request'].user

        if not user.check_password(value):
            raise serializers.ValidationError(
                'Your current password is incorrect.'
            )

        return value

    def validate(self, attrs):
        if attrs['new_password'] != attrs['confirm_password']:
            raise serializers.ValidationError({
                'confirm_password': 'New passwords do not match.'
            })

        validate_password(
            attrs['new_password'],
            user=self.context['request'].user
        )

        return attrs

    def save(self, **kwargs):
        user = self.context['request'].user
        user.set_password(self.validated_data['new_password'])
        user.save(update_fields=['password'])

        return user


class ProfilePhotoSerializer(serializers.ModelSerializer):
    profile_photo = serializers.ImageField(required=True)

    class Meta:
        model = UserProfile
        fields = ['profile_photo']

    def validate_profile_photo(self, value):
        max_size = 5 * 1024 * 1024  # 5 MB

        if value.size > max_size:
            raise serializers.ValidationError(
                'Profile photo must be 5 MB or smaller.'
            )

        return value


class BudgetSerializer(serializers.ModelSerializer):

    category_name = serializers.CharField(
        source='category.name',
        read_only=True
    )

    class Meta:
        model = Budget
        fields = [
            'id',
            'category',
            'category_name',
            'amount',
            'month',
            'year',
            'created_at',
            'updated_at',
        ]

        read_only_fields = [
            'id',
            'created_at',
            'updated_at',
        ]

    def validate_amount(self, value):
        if value <= 0:
            raise serializers.ValidationError(
                'Budget amount must be greater than zero.'
            )

        return value

    def validate_month(self, value):
        if value < 1 or value > 12:
            raise serializers.ValidationError(
                'Month must be between 1 and 12.'
            )

        return value

    def validate_year(self, value):
        if value < 2000 or value > 2100:
            raise serializers.ValidationError(
                'Enter a valid budget year.'
            )

        return value

    def validate(self, attrs):
        category = attrs.get(
            'category',
            getattr(self.instance, 'category', None)
        )

        if category:
            user = self.context['request'].user

            if category.user_id not in (None, user.id):
                raise serializers.ValidationError({
                    'category': 'You cannot use another user category.'
                })

            if category.category_type != 'expense':
                raise serializers.ValidationError({
                    'category': 'Budgets can only be created for expense categories.'
                })

        return attrs

    def create(self, validated_data):
        return Budget.objects.create(
            user=self.context['request'].user,
            **validated_data
        )


class RecurringTransactionSerializer(serializers.ModelSerializer):

    category_name = serializers.CharField(
        source='category.name',
        read_only=True
    )

    class Meta:
        model = RecurringTransaction
        fields = [
            'id',
            'transaction_type',
            'category',
            'category_name',
            'amount',
            'description',
            'frequency',
            'start_date',
            'end_date',
            'next_due_date',
            'is_active',
            'last_generated_date',
            'created_at',
            'updated_at',
        ]

        read_only_fields = [
            'id',
            'next_due_date',
            'last_generated_date',
            'created_at',
            'updated_at',
        ]

    def validate_amount(self, value):
        if value <= 0:
            raise serializers.ValidationError(
                'Amount must be greater than zero.'
            )
        return value

    def validate(self, attrs):
        category = attrs.get(
            'category',
            getattr(self.instance, 'category', None)
        )

        transaction_type = attrs.get(
            'transaction_type',
            getattr(self.instance, 'transaction_type', None)
        )

        user = self.context['request'].user

        if category:
            if category.user_id not in (None, user.id):
                raise serializers.ValidationError({
                    'category': 'You cannot use another user category.'
                })

            if category.category_type != transaction_type:
                raise serializers.ValidationError({
                    'category': 'Category type must match transaction type.'
                })

        start_date = attrs.get(
            'start_date',
            getattr(self.instance, 'start_date', None)
        )

        end_date = attrs.get(
            'end_date',
            getattr(self.instance, 'end_date', None)
        )

        if start_date and end_date and end_date < start_date:
            raise serializers.ValidationError({
                'end_date': 'End date cannot be before start date.'
            })

        return attrs

    def create(self, validated_data):
        validated_data['next_due_date'] = validated_data['start_date']

        return RecurringTransaction.objects.create(
            user=self.context['request'].user,
            **validated_data
        )
