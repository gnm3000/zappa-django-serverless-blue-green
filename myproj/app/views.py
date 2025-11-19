from django.shortcuts import render

# Create your views here.
from django.http import HttpResponse


def hello(request):
    return HttpResponse("Hello from Django on Lambda (Zappa)")


def hi(request, name):
    return HttpResponse(f"Hi {name}")
