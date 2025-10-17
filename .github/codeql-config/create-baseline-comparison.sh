#!/bin/bash

# Create Baseline Comparison Script
# This creates a baseline branch with old CodeQL configuration for comparison

set -e

echo "📊 Creating Baseline Comparison"
echo "============================="

# Configuration
GITHUB_USERNAME=$(gh api user --jq .login)
TEST_REPO_NAME="test-codeql-optimization"

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Function to create baseline workflow
create_baseline_workflow() {
    print_status "Creating baseline workflow with old CodeQL configuration..."
    
    # Create baseline workflow (old configuration)
    cat > .github/workflows/baseline-ci.yml << 'EOF'
name: 'Baseline CodeQL (Old Configuration)'

on:
  push:
    branches:
      - baseline

jobs:
  baseline-codeql:
    name: 'Baseline CodeQL Analysis'
    runs-on: ubuntu-latest
    permissions:
      security-events: write
      actions: read
      contents: read
    steps:
      - uses: actions/checkout@v4
      
      - name: Set up Go
        uses: actions/setup-go@v4
        with:
          go-version: '1.21'
      
      - name: Initialize CodeQL (Baseline)
        uses: github/codeql-action/init@v2
        with:
          languages: go
          build-mode: manual
      
      - name: Perform CodeQL Analysis (Baseline)
        uses: github/codeql-action/analyze@v2
        with:
          category: "/language:go/baseline"
EOF

    print_success "Baseline workflow created"
}

# Function to create comparison script
create_comparison_script() {
    print_status "Creating comparison script..."
    
    cat > compare-results.sh << 'EOF'
#!/bin/bash

# CodeQL Results Comparison Script

echo "📊 CodeQL Results Comparison"
echo "==========================="

REPO_NAME="test-codeql-optimization"
GITHUB_USERNAME=$(gh api user --jq .login)

echo ""
echo "🔍 Fetching alert data..."

# Function to get alerts for a specific category
get_alerts() {
    local category=$1
    local description=$2
    
    echo ""
    echo "📈 $description"
    echo "=================="
    
    # Get alerts using GitHub API
    alerts=$(gh api repos/$GITHUB_USERNAME/$REPO_NAME/code-scanning/alerts --jq ".[] | select(.rule.category | contains(\"$category\"))")
    
    if [ -z "$alerts" ]; then
        echo "No alerts found for $description"
        return
    fi
    
    total=$(echo "$alerts" | jq -s 'length')
    open=$(echo "$alerts" | jq -s '[.[] | select(.state == "open")] | length')
    dismissed=$(echo "$alerts" | jq -s '[.[] | select(.state == "dismissed")] | length')
    
    echo "Total Alerts: $total"
    echo "Open Alerts: $open"
    echo "Dismissed Alerts: $dismissed"
    
    if [ "$total" -gt 0 ]; then
        false_positive_rate=$(echo "scale=1; $dismissed * 100 / $total" | bc)
        echo "False Positive Rate: $false_positive_rate%"
    fi
    
    # Show top alert types
    echo ""
    echo "Top Alert Types:"
    echo "$alerts" | jq -s '[.[] | .rule.name] | group_by(.) | map({rule: .[0], count: length}) | sort_by(.count) | reverse | .[0:5] | .[] | "  \(.rule): \(.count) alerts"'
}

# Get baseline results
get_alerts "baseline" "Baseline (Old Configuration)"

# Get optimized results  
get_alerts "high-precision" "Optimized (New Configuration)"

echo ""
echo "📊 Summary:"
echo "==========="
echo "Compare the results above to see the improvement."
echo "Expected improvements:"
echo "- 80-90% reduction in total alerts"
echo "- 70-80% reduction in false positives"
echo "- Higher confidence in remaining alerts"

EOF

    chmod +x compare-results.sh
    print_success "Comparison script created"
}

# Main execution
main() {
    if [ ! -d "$TEST_REPO_NAME" ]; then
        print_warning "Test repository directory not found. Please run setup-personal-actions.sh first."
        exit 1
    fi
    
    cd "$TEST_REPO_NAME"
    
    # Create baseline branch
    print_status "Creating baseline branch..."
    git checkout -b baseline 2>/dev/null || git checkout baseline
    
    # Create baseline workflow
    create_baseline_workflow
    
    # Create comparison script
    create_comparison_script
    
    # Commit baseline
    git add .
    git commit -m "Add baseline CodeQL configuration for comparison" || true
    git push origin baseline
    
    print_success "Baseline branch created and pushed"
    
    echo ""
    echo "🎯 Next steps:"
    echo "1. Wait for baseline workflow to complete:"
    echo "   https://github.com/$GITHUB_USERNAME/$TEST_REPO_NAME/actions"
    echo ""
    echo "2. Run comparison script:"
    echo "   ./compare-results.sh"
    echo ""
    echo "3. Compare results:"
    echo "   - Baseline: https://github.com/$GITHUB_USERNAME/$TEST_REPO_NAME/security/code-scanning?query=branch%3Abaseline"
    echo "   - Optimized: https://github.com/$GITHUB_USERNAME/$TEST_REPO_NAME/security/code-scanning?query=branch%3Amain"
}

main "$@"
