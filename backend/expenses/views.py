
from django.contrib.auth import get_user_model
from django.db.models import Q

from rest_framework import generics, status
from rest_framework.views import APIView
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response

from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework.parsers import MultiPartParser, FormParser

from .models import *
from .serializers import *

User = get_user_model()

# ==========================================
# HOME API
# ==========================================

@api_view(['GET'])
@permission_classes([AllowAny])
def home_api(request):
    return Response({
        'message': 'Expense Tracker API is working!',
        'status': 'success'
    })

# ==========================================
# USER REGISTRATION
# ==========================================

class RegisterView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        serializer = RegisterSerializer(data=request.data)

        if serializer.is_valid():
            user = serializer.save()

            return Response({
                'message': 'Registration successful!',
                'user': {
                    'id': user.id,
                    'name': user.get_full_name(),
                    'email': user.email,
                }
            }, status=status.HTTP_201_CREATED)

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )

# ==========================================
# USER LOGIN
# ==========================================

class LoginView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        email = request.data.get('email', '').strip().lower()
        password = request.data.get('password', '')

        if not email or not password:
            return Response({
                'error': 'Email and password are required.'
            }, status=status.HTTP_400_BAD_REQUEST)

        user = User.objects.filter(email__iexact=email).first()

        if user is None or not user.check_password(password):
            return Response({
                'error': 'Invalid email or password.'
            }, status=status.HTTP_401_UNAUTHORIZED)

        if not user.is_active:
            return Response({
                'error': 'This account is inactive.'
            }, status=status.HTTP_403_FORBIDDEN)

        refresh = RefreshToken.for_user(user)

        return Response({
            'message': 'Login successful!',
            'access': str(refresh.access_token),
            'refresh': str(refresh),
            'user': {
                'id': user.id,
                'name': user.get_full_name(),
                'email': user.email,
            }
        }, status=status.HTTP_200_OK)

# ==========================================
# USER PROFILE
# ==========================================

class ProfileView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        serializer = UserProfileSerializer(request.user)
        data = serializer.data

        profile = getattr(request.user, 'profile', None)

        data['profile_photo'] = (
            request.build_absolute_uri(profile.profile_photo.url)
            if profile and profile.profile_photo
            else None
        )

        return Response(data, status=status.HTTP_200_OK)

    def put(self, request):
        serializer = UserProfileSerializer(
            request.user,
            data=request.data
        )

        if serializer.is_valid():
            serializer.save()

            return Response({
                'message': 'Profile updated successfully!',
                'user': serializer.data,
            }, status=status.HTTP_200_OK)

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )

    def patch(self, request):
        serializer = UserProfileSerializer(
            request.user,
            data=request.data,
            partial=True
        )

        if serializer.is_valid():
            serializer.save()

            return Response({
                'message': 'Profile updated successfully!',
                'user': serializer.data,
            }, status=status.HTTP_200_OK)

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )


# ==========================================
# PROFILE PHOTO UPLOAD AND DELETE
# ==========================================

class ProfilePhotoView(APIView):
    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]

    def post(self, request):
        profile, created = UserProfile.objects.get_or_create(
            user=request.user
        )

        serializer = ProfilePhotoSerializer(
            profile,
            data=request.data,
            partial=True
        )

        if serializer.is_valid():
            serializer.save()

            photo_url = request.build_absolute_uri(
                profile.profile_photo.url
            )

            return Response({
                'message': 'Profile photo uploaded successfully.',
                'profile_photo': photo_url,
            }, status=status.HTTP_200_OK)

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )

    def delete(self, request):
        profile = getattr(request.user, 'profile', None)

        if profile is None or not profile.profile_photo:
            return Response({
                'message': 'No profile photo found.'
            }, status=status.HTTP_404_NOT_FOUND)

        profile.profile_photo.delete(save=False)
        profile.profile_photo = None
        profile.save(update_fields=['profile_photo', 'updated_at'])

        return Response({
            'message': 'Profile photo removed successfully.'
        }, status=status.HTTP_200_OK)

# ==========================================
# CHANGE USER PASSWORD
# ==========================================

class ChangePasswordView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        serializer = ChangePasswordSerializer(
            data=request.data,
            context={'request': request}
        )

        if serializer.is_valid():
            serializer.save()

            return Response({
                'message': 'Password changed successfully. Please log in again.'
            }, status=status.HTTP_200_OK)

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )


# ==========================================
# USER LOGOUT
# ==========================================

class LogoutView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        refresh_token = request.data.get('refresh')

        if not refresh_token:
            return Response({
                'error': 'Refresh token is required.'
            }, status=status.HTTP_400_BAD_REQUEST)

        try:
            token = RefreshToken(refresh_token)
            token.blacklist()

            return Response({
                'message': 'Logout successful.'
            })

        except TokenError:
            return Response({
                'error': 'Invalid or expired refresh token.'
            }, status=status.HTTP_400_BAD_REQUEST)

# ==========================================
# CATEGORY LIST AND CREATE
# ==========================================

class CategoryListCreateView(generics.ListCreateAPIView):
    serializer_class = CategorySerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Category.objects.filter(
            Q(user=self.request.user) |
            Q(user__isnull=True)
        ).order_by('name')

# ==========================================
# CATEGORY UPDATE AND DELETE
# ==========================================

class CategoryDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = CategorySerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Category.objects.filter(
            user=self.request.user
        )

# ==========================================
# TRANSACTION LIST AND CREATE
# ==========================================

class TransactionListCreateView(generics.ListCreateAPIView):
    serializer_class = TransactionSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        queryset = Transaction.objects.filter(
            user=self.request.user
        ).select_related('category')

        transaction_type = self.request.query_params.get('type')

        if transaction_type in ['income', 'expense']:
            queryset = queryset.filter(
                transaction_type=transaction_type
            )

        return queryset

# ==========================================
# TRANSACTION UPDATE AND DELETE
# ==========================================

class TransactionDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = TransactionSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Transaction.objects.filter(
            user=self.request.user
        ).select_related('category')

# ==========================================
# USER FINANCIAL SETTINGS / OPENING BALANCE
# ==========================================

class FinancialSettingsView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        settings, created = UserFinancialSettings.objects.get_or_create(
            user=request.user
        )

        serializer = UserFinancialSettingsSerializer(settings)

        return Response(serializer.data, status=status.HTTP_200_OK)

    def put(self, request):
        settings, created = UserFinancialSettings.objects.get_or_create(
            user=request.user
        )

        serializer = UserFinancialSettingsSerializer(
            settings,
            data=request.data,
            partial=True,
        )

        if serializer.is_valid():
            serializer.save()

            return Response({
                'message': 'Opening balance saved successfully!',
                'financial_settings': serializer.data,
            }, status=status.HTTP_200_OK)

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST,
        )


# ==========================================
# BUDGET LIST AND CREATE
# ==========================================

class BudgetListCreateView(generics.ListCreateAPIView):
    serializer_class = BudgetSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        queryset = Budget.objects.filter(
            user=self.request.user
        ).select_related('category')

        month = self.request.query_params.get('month')
        year = self.request.query_params.get('year')

        if month:
            queryset = queryset.filter(month=month)

        if year:
            queryset = queryset.filter(year=year)

        return queryset



# ==========================================
# BUDGET UPDATE AND DELETE
# ==========================================

class BudgetDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = BudgetSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Budget.objects.filter(
            user=self.request.user
        ).select_related('category')


# ==========================================
# RECURRING TRANSACTION LIST AND CREATE
# ==========================================

class RecurringTransactionListCreateView(generics.ListCreateAPIView):
    serializer_class = RecurringTransactionSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return RecurringTransaction.objects.filter(
            user=self.request.user
        ).select_related('category')


# ==========================================
# RECURRING TRANSACTION UPDATE AND DELETE
# ==========================================

class RecurringTransactionDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = RecurringTransactionSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return RecurringTransaction.objects.filter(
            user=self.request.user
        ).select_related('category')
