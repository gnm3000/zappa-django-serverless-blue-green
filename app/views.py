from django.http import HttpResponse


def hello(request):
    return HttpResponse("Hello from Django on Lambda (Zappa)")
def root(request):
    return HttpResponse("OK ROOT")


def hi(request, name):
    return HttpResponse(f"Hi {name}")


def health(request):
    """Simple readiness endpoint consumed by CodeDeploy hook Lambdas."""
    return HttpResponse("OK")


def home(request):
    """Root endpoint to satisfy API Gateway health probes."""
    return HttpResponse("OK")
