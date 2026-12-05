
from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from . import views

urlpatterns = [
    # Home
    path('', views.home_api, name='home_api'),

    # Authentication
    path('register/', views.RegisterView.as_view(), name='register'),
    path('login/', views.LoginView.as_view(), name='login'),
    path('profile/', views.ProfileView.as_view(), name='profile'),
    path(
    'profile/photo/',
    views.ProfilePhotoView.as_view(),
    name='profile-photo'
    ),
    path('logout/', views.LogoutView.as_view(), name='logout'),
    path(
        'change-password/',
        views.ChangePasswordView.as_view(),
        name='change-password'
    ),
    path(
        'token/refresh/',
        TokenRefreshView.as_view(),
        name='token_refresh'
    ),

    # Categories
    path(
        'categories/',
        views.CategoryListCreateView.as_view(),
        name='category-list-create'
    ),
    path(
        'categories/<int:pk>/',
        views.CategoryDetailView.as_view(),
        name='category-detail'
    ),

    # Transactions
    path(
        'transactions/',
        views.TransactionListCreateView.as_view(),
        name='transaction-list-create'
    ),
    path(
        'transactions/<int:pk>/',
        views.TransactionDetailView.as_view(),
        name='transaction-detail'
    ),
    # ==========================================
    # BUDGETS
    # ==========================================

    path(
        'budgets/',
        views.BudgetListCreateView.as_view(),
        name='budget-list-create'
    ),

    path(
        'budgets/<int:pk>/',
        views.BudgetDetailView.as_view(),
        name='budget-detail'
    ),
    path('recurring-transactions/', views.RecurringTransactionListCreateView.as_view(), name='recurring-transaction-list-create'),

    path('recurring-transactions/<int:pk>/', views.RecurringTransactionDetailView.as_view(), name='recurring-transaction-detail'),

    # Financial Settings
    path(
        'financial-settings/',
        views.FinancialSettingsView.as_view(),
        name='financial-settings'
    ),
]
